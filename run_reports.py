"""
Build the DuckDB database from the CSVs and run every report.

Usage:
    python run_reports.py              # run all reports, print and save to results/
    python run_reports.py ar_aging     # run only reports whose file name contains "ar_aging"

Results are written to results/<report_name>.csv.
"""

import csv
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "data"
DB_PATH = ROOT / "finance.duckdb"
RESULTS = ROOT / "results"

TABLES = [
    "chart_of_accounts", "customers", "vendors",
    "ar_invoices", "ar_payments", "ap_bills", "ap_payments",
    "gl_entries", "budget",
]


def build_database(con):
    con.execute((ROOT / "schema" / "create_tables.sql").read_text())
    for table in TABLES:
        path = (DATA / f"{table}.csv").as_posix()
        con.execute(f"COPY {table} FROM '{path}' (HEADER)")


def run_query(con, sql_file):
    rel = con.sql(sql_file.read_text())
    print(f"\n=== {sql_file.relative_to(ROOT)} ===")
    rel.show(max_rows=60, max_width=250)
    out = RESULTS / f"{sql_file.stem}.csv"
    with open(out, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(rel.columns)
        w.writerows(rel.fetchall())


def main():
    pattern = sys.argv[1] if len(sys.argv) > 1 else ""
    if not (DATA / "gl_entries.csv").exists():
        sys.exit("No data found. Run: python data/generate_data.py")
    RESULTS.mkdir(exist_ok=True)
    con = duckdb.connect(str(DB_PATH))
    build_database(con)
    files = sorted((ROOT / "queries").glob("*.sql")) + sorted((ROOT / "queries" / "checks").glob("*.sql"))
    for f in files:
        if pattern in f.stem:
            run_query(con, f)
    con.close()
    print(f"\nSaved results to {RESULTS.relative_to(ROOT)}/")


if __name__ == "__main__":
    main()
