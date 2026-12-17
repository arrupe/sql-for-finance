#!/usr/bin/env bash
# Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
# Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
# Copyright (c) 2026 Matt Burke. Licensed under the MIT License.
# Run every BigQuery report and print the results.
#
# Usage (from the repo root):
#   bash bigquery/run_reports.sh              # all reports
#   bash bigquery/run_reports.sh ar_aging     # only files whose name contains "ar_aging"

set -euo pipefail
cd "$(dirname "$0")/.."

PATTERN="${1:-}"

for f in bigquery/queries/*.sql bigquery/queries/checks/*.sql; do
  case "$(basename "$f")" in
    *"${PATTERN}"*) ;;
    *) continue ;;
  esac
  echo
  echo "=== ${f} ==="
  bq query --use_legacy_sql=false --format=pretty --max_rows=100 < "$f"
done
