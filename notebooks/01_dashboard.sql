-- Databricks notebook source
-- MAGIC %md
-- MAGIC # The sales dashboard
-- MAGIC One query, run on a SQL warehouse. Run it, then run it again and open the query profile.

-- COMMAND ----------

/* dashboard */
SELECT n.n_name AS country,
       date_trunc('MONTH', o.o_orderdate) AS month,
       ROUND(SUM(l.l_extendedprice * (1 - l.l_discount)), 2) AS revenue
FROM samples.tpch.lineitem l
JOIN samples.tpch.orders o   ON l.l_orderkey = o.o_orderkey
JOIN samples.tpch.customer c ON o.o_custkey = c.c_custkey
JOIN samples.tpch.nation n   ON c.c_nationkey = n.n_nationkey
GROUP BY ALL
ORDER BY country, month

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Same query, result cache off
-- MAGIC For testing only: every run now does the real work.

-- COMMAND ----------

SET use_cached_result = false

-- COMMAND ----------

/* dashboard no cache */
SELECT n.n_name AS country,
       date_trunc('MONTH', o.o_orderdate) AS month,
       ROUND(SUM(l.l_extendedprice * (1 - l.l_discount)), 2) AS revenue
FROM samples.tpch.lineitem l
JOIN samples.tpch.orders o   ON l.l_orderkey = o.o_orderkey
JOIN samples.tpch.customer c ON o.o_custkey = c.c_custkey
JOIN samples.tpch.nation n   ON c.c_nationkey = n.n_nationkey
GROUP BY ALL
ORDER BY country, month

-- COMMAND ----------

SET use_cached_result = true
