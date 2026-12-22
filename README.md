<div align="center">

# Databricks SQL Warehouses

**One sales dashboard on a SQL warehouse (the compute that runs your SQL), and the queries that show why it stays up, queues or runs slowly.**

[Databricks Free Edition](https://signup.databricks.com/) · [Databricks 101 video](https://youtu.be/SelEvwHQQ2Y)

Code for the First Principles Data Engineering video.

</div>

```mermaid
flowchart LR
  A["01_dashboard<br/>cold start and caches"] --> W(["SQL warehouse"])
  B["02_keep_alive<br/>the ping mistake"] --> W
  C["04_queue<br/>forty at once"] --> W
  W --> D["system tables"] --> E["03_diagnose<br/>what is wrong"]
```

## Try it

1. Sign up for [Databricks Free Edition](https://signup.databricks.com/).
2. In your workspace, create a **Git folder** with this repo's URL and open `notebooks/`.
3. Open `01_dashboard`, attach a SQL warehouse and **Run all**.
4. Run `04_queue` on **serverless notebook compute**.
5. Run `03_diagnose` on the warehouse. It needs read access to the `system` catalog, and history rows can take up to an hour to appear.

From one run on a Serverless 2X-Small:

```text
warehouse stopped, first query      4 to 8 s
result cache off, disk cache warm   about 2 s
result cache on                     about 0.5 s, 0 rows read
one person                          about 2.4 s
40 people at once, median           about 14.5 s
```

## What is inside

| Notebook | What it does | Run it on |
|---|---|---|
| [`01_dashboard`](notebooks/01_dashboard.sql) | one dashboard query on `samples.tpch`, with the result cache on and off | SQL warehouse |
| [`02_keep_alive`](notebooks/02_keep_alive.sql) | `SELECT 1`, the ping that stops auto-stop from working | SQL warehouse, on a schedule |
| [`03_diagnose`](notebooks/03_diagnose.sql) | settings, pings, idle time, queue, cold starts, spill, cache and DBUs | SQL warehouse |
| [`04_queue`](notebooks/04_queue.py) | the dashboard query once, then 40 copies together | serverless notebook compute |

## The keep-alive mistake

Schedule `02_keep_alive` every 5 minutes on a warehouse with a 10 minute auto-stop, and watch it stay up.

> [!WARNING]
> **Pause the schedule when you are done.** The warehouse runs, and on a paid workspace bills, for as long as the ping does.

What `03_diagnose` showed after a week that included the pings:

| Check | Result |
|---|---|
| Settings | Serverless, 2X-Small, auto-stop 10 |
| Pings | 7 from Databricks Jobs, 5 minutes apart |
| Idle time | up 91 minutes, a query running in 3 (97% idle) |
| Queue and spill | 30 queries queued, worst about 19 s, no spill |

## Cost and limits

> [!NOTE]
> - Free Edition costs nothing but has a daily compute quota. It gives one 2X-Small warehouse, and its settings can't be edited.
> - The timings are from one run, so use them to compare, not as a benchmark.
> - Nothing creates tables. No secrets or tokens are needed.

## License

[MIT](LICENSE)
