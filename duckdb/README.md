# DuckDB version

The seven reports written for [DuckDB](https://duckdb.org), a free database that runs as a single file with no server. This is the quickest way to run everything locally.

## Run it

From the repo root:

```bash
pip install -r requirements.txt
python duckdb/run_reports.py                 # all reports
python duckdb/run_reports.py trial_balance   # one report
```

The script builds `duckdb/finance.duckdb` from the CSVs in `data/`, runs every file in `queries/`, prints the results, and saves each one to `results/`.

## Files

| Folder | What's in it |
|--------|--------------|
| `queries/` | The six reports plus the subledger tie-out check |
| `schema/` | `CREATE TABLE` statements for all nine tables |
| `results/` | Output of each report as CSV |

The same reports in BigQuery SQL are in [../bigquery/](../bigquery/).
