# BigQuery version

The same seven reports, written in BigQuery's GoogleSQL dialect. The results match the DuckDB versions in `duckdb/queries/` row for row.

## Setup (one time)

You need a Google Cloud project. The free [BigQuery sandbox](https://cloud.google.com/bigquery/docs/sandbox) works and doesn't need a credit card. A dataset this small uses a tiny fraction of the free monthly limits.

Sandbox note: tables expire after 60 days. If that happens, just rerun the load script.

1. Install the Google Cloud CLI, which includes the `bq` command:
   ```bash
   brew install --cask google-cloud-sdk
   ```
2. Sign in and choose your project:
   ```bash
   gcloud init
   ```

## Load the data

From the repo root:

```bash
bash bigquery/load_data.sh
```

This creates a dataset called `sql_for_finance` and loads all nine CSVs from `data/`. It's safe to rerun; each table is replaced.

## Run the reports

```bash
bash bigquery/run_reports.sh               # all reports
bash bigquery/run_reports.sh trial_balance # one report
```

Or open the [BigQuery console](https://console.cloud.google.com/bigquery), paste any file from `bigquery/queries/` into the editor, and click Run.

## What changed from the DuckDB version

| What | DuckDB | BigQuery |
|------|--------|----------|
| Table names | `ar_invoices` | `sql_for_finance.ar_invoices` (dataset required) |
| Days between dates | `date_diff('day', start, end)` | `DATE_DIFF(end, start, DAY)` |
| First of month | `date_trunc('month', d)` | `DATE_TRUNC(d, MONTH)` |
| Format a date | `strftime(d, '%Y-%m')` | `FORMAT_DATE('%Y-%m', d)` |
| Year of a date | `year(d)` | `EXTRACT(YEAR FROM d)` |
| Group by | `GROUP BY ALL` | columns listed out |
| Safe percent | `x / NULLIF(y, 0)` | `SAFE_DIVIDE(x, y)` |
| Decimal and text types | `DECIMAL`, `VARCHAR` | `NUMERIC`, `STRING` |

Two things worth knowing in BigQuery:

- **Argument order for DATE_DIFF is reversed** compared to most databases: the later date comes first.
- **SAFE_DIVIDE** returns NULL instead of erroring when dividing by zero. It's the BigQuery way to write a percent-change column.
