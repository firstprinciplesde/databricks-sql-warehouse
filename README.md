# Databricks SQL warehouses: find what's costing you, then fix it

One small sales dashboard on `samples.tpch`, and the queries that show why a SQL warehouse stays up, queues or runs slowly.

| Notebook | What it does |
|---|---|
| `notebooks/01_dashboard` | The dashboard query, with the result cache on and off |
| `notebooks/02_keep_alive` | `SELECT 1` on a schedule: the mistake that stops auto-stop from working |
| `notebooks/03_diagnose` | Settings, pings, idle time, queue, cold starts, spill, cache and DBUs from system tables |

## Run it
1. In your workspace: **Create**, **Git folder**, paste this repo's URL.
2. Open a notebook, attach a SQL warehouse, **Run all**.
3. `03_diagnose` needs read access to the `system` catalog. History rows can take up to an hour to appear.

Works on Databricks Free Edition. Free Edition has one 2X-Small warehouse and its settings can't be edited.

To reproduce the keep-alive mistake, schedule `02_keep_alive` every 5 minutes, watch the warehouse, then **pause the schedule**. It costs money for as long as it runs.
