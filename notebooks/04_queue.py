# Databricks notebook source
# MAGIC %md
# MAGIC # Monday morning: many people open the dashboard at once
# MAGIC Runs the dashboard query once, then 40 copies together, on your SQL warehouse. Each copy has a different filter so the result cache can't answer it.
# MAGIC Run this notebook on **serverless** notebook compute.

# COMMAND ----------

import time
from concurrent.futures import ThreadPoolExecutor
from databricks.sdk import WorkspaceClient
from databricks.sdk.service.sql import StatementState

dbutils.widgets.text("warehouse_id", "")
dbutils.widgets.text("users", "40")

w = WorkspaceClient()
warehouse_id = dbutils.widgets.get("warehouse_id") or next(iter(w.warehouses.list())).id
users = int(dbutils.widgets.get("users"))


def dashboard_query(i):
    return f"""/* queue demo {i} {time.time()} */
    SELECT n.n_name AS country, date_trunc('MONTH', o.o_orderdate) AS month,
           ROUND(SUM(l.l_extendedprice * (1 - l.l_discount)), 2) AS revenue
    FROM samples.tpch.lineitem l
    JOIN samples.tpch.orders o   ON l.l_orderkey = o.o_orderkey
    JOIN samples.tpch.customer c ON o.o_custkey = c.c_custkey
    JOIN samples.tpch.nation n   ON c.c_nationkey = n.n_nationkey
    WHERE l.l_quantity <> {i}.5
    GROUP BY ALL"""


def run(i):
    start = time.time()
    r = w.statement_execution.execute_statement(warehouse_id=warehouse_id, statement=dashboard_query(i), wait_timeout="50s")
    while r.status.state in (StatementState.PENDING, StatementState.RUNNING):
        time.sleep(1)
        r = w.statement_execution.get_statement(r.statement_id)
    assert r.status.state == StatementState.SUCCEEDED, r.status.error
    return time.time() - start

# COMMAND ----------

run(100)  # wake the warehouse
alone = run(101)

with ThreadPoolExecutor(users) as pool:
    together = sorted(pool.map(run, range(users)))

print(f"One person:         {alone:.1f} s")
print(f"{users} people, median: {together[users // 2]:.1f} s")
print(f"{users} people, worst:  {together[-1]:.1f} s")
