-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Find what's wrong with a warehouse
-- MAGIC Needs access to the `system` catalog. Every query groups by warehouse, so it works with one or many.

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 1. What is it set to?

-- COMMAND ----------

SELECT warehouse_name, warehouse_type, warehouse_size, min_clusters, max_clusters, auto_stop_minutes, warehouse_channel
FROM system.compute.warehouses
QUALIFY ROW_NUMBER() OVER (PARTITION BY warehouse_id ORDER BY change_time DESC) = 1
  AND delete_time IS NULL

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 2. Is something pinging it?

-- COMMAND ----------

WITH pings AS (
  SELECT compute.warehouse_id AS warehouse_id, client_application, start_time,
         timestampdiff(SECOND, LAG(start_time) OVER (PARTITION BY compute.warehouse_id ORDER BY start_time), start_time) AS gap_s
  FROM system.query.history
  WHERE start_time >= current_timestamp() - INTERVAL 7 DAYS
    AND lower(trim(statement_text)) RLIKE '^select[ ]+1[ ]*;?$'
)
SELECT warehouse_id, client_application, COUNT(*) AS pings,
       ROUND(percentile(gap_s, 0.5) / 60, 1) AS median_minutes_between,
       MIN(start_time) AS first_ping, MAX(start_time) AS last_ping
FROM pings
GROUP BY ALL
ORDER BY pings DESC

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 3. How much of its up time did any work?
-- MAGIC Up time from start and stop events, busy time from overlapping queries merged together. `SELECT 1` doesn't count as work.

-- COMMAND ----------

WITH events AS (
  SELECT warehouse_id, event_type, event_time,
         LEAD(event_time) OVER (PARTITION BY warehouse_id ORDER BY event_time) AS next_time
  FROM system.compute.warehouse_events
  WHERE event_time >= current_timestamp() - INTERVAL 7 DAYS
    AND event_type IN ('STARTING', 'STOPPED')
),
up AS (
  SELECT warehouse_id, COUNT(*) AS starts,
         SUM(timestampdiff(SECOND, event_time, COALESCE(next_time, current_timestamp()))) AS up_s
  FROM events WHERE event_type = 'STARTING'
  GROUP BY warehouse_id
),
q AS (
  SELECT compute.warehouse_id AS warehouse_id, start_time AS s, end_time AS e
  FROM system.query.history
  WHERE start_time >= current_timestamp() - INTERVAL 7 DAYS
    AND compute.warehouse_id IS NOT NULL
    AND NOT lower(trim(statement_text)) RLIKE '^select[ ]+1[ ]*;?$'
),
marked AS (
  SELECT *, CASE WHEN s <= MAX(e) OVER (PARTITION BY warehouse_id ORDER BY s
                 ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) THEN 0 ELSE 1 END AS new_block
  FROM q
),
blocks AS (
  SELECT warehouse_id, s, e, SUM(new_block) OVER (PARTITION BY warehouse_id ORDER BY s) AS block
  FROM marked
),
busy AS (
  SELECT warehouse_id, SUM(block_s) AS busy_s FROM (
    SELECT warehouse_id, block, timestampdiff(SECOND, MIN(s), MAX(e)) AS block_s
    FROM blocks GROUP BY warehouse_id, block
  ) GROUP BY warehouse_id
)
SELECT u.warehouse_id, u.starts,
       ROUND(u.up_s / 60) AS up_minutes,
       ROUND(COALESCE(b.busy_s, 0) / 60) AS busy_minutes,
       ROUND(100 * (1 - COALESCE(b.busy_s, 0) / u.up_s)) AS idle_percent
FROM up u LEFT JOIN busy b USING (warehouse_id)

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 4. Why were queries slow? Queue, cold start, spill or cache

-- COMMAND ----------

SELECT compute.warehouse_id AS warehouse_id,
       COUNT(*) AS queries,
       COUNT_IF(waiting_at_capacity_duration_ms > 0) AS queued,
       MAX(waiting_at_capacity_duration_ms) / 1000 AS worst_queue_s,
       COUNT_IF(waiting_for_compute_duration_ms > 1000) AS waited_for_start,
       ROUND(100 * SUM(waiting_at_capacity_duration_ms) / NULLIF(SUM(total_duration_ms), 0), 1) AS queue_wait_percent,
       ROUND(100 * SUM(waiting_for_compute_duration_ms) / NULLIF(SUM(total_duration_ms), 0), 1) AS startup_wait_percent,
       COUNT_IF(spilled_local_bytes > 0) AS spilled,
       COUNT_IF(from_result_cache) AS from_result_cache
FROM system.query.history
WHERE start_time >= current_timestamp() - INTERVAL 7 DAYS
  AND compute.warehouse_id IS NOT NULL
  AND statement_type = 'SELECT'
GROUP BY ALL

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 5. What did it use?

-- COMMAND ----------

SELECT usage_date, usage_metadata.warehouse_id AS warehouse_id, ROUND(SUM(usage_quantity), 2) AS dbus
FROM system.billing.usage
WHERE usage_metadata.warehouse_id IS NOT NULL
  AND usage_date >= current_date() - INTERVAL 7 DAYS
GROUP BY ALL
ORDER BY usage_date DESC
