#!/usr/bin/env bash
# Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
# Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
# Copyright (c) 2026 Matt Burke. Licensed under the MIT License.
# Load the CSVs in data/ into a BigQuery dataset named sql_for_finance.
#
# Before running:
#   1. Install the Google Cloud CLI (includes bq):  brew install --cask google-cloud-sdk
#   2. Sign in and pick your project:               gcloud init
#
# Usage (from the repo root):  bash bigquery/load_data.sh
# Safe to rerun: each table is replaced, not appended.

set -euo pipefail

DATASET="sql_for_finance"   # the queries in bigquery/queries/ expect this name
cd "$(dirname "$0")/.."

echo "Creating dataset ${DATASET} (if it doesn't exist)..."
bq mk --force --dataset "${DATASET}"

load() {
  local table="$1" schema="$2"
  echo "Loading ${table}..."
  bq load --replace --source_format=CSV --skip_leading_rows=1 \
    "${DATASET}.${table}" "data/${table}.csv" "${schema}"
}

load chart_of_accounts "account_number:INTEGER,account_name:STRING,account_type:STRING,normal_balance:STRING,statement:STRING,fs_line:STRING,fs_sort:INTEGER"
load customers         "customer_id:INTEGER,customer_name:STRING,payment_terms_days:INTEGER"
load vendors           "vendor_id:INTEGER,vendor_name:STRING,payment_terms_days:INTEGER,default_expense_account:INTEGER"
load ar_invoices       "invoice_id:STRING,customer_id:INTEGER,invoice_date:DATE,due_date:DATE,amount:NUMERIC"
load ar_payments       "payment_id:STRING,invoice_id:STRING,payment_date:DATE,amount:NUMERIC"
load ap_bills          "bill_id:STRING,vendor_id:INTEGER,bill_date:DATE,due_date:DATE,amount:NUMERIC,expense_account:INTEGER,memo:STRING"
load ap_payments       "payment_id:STRING,bill_id:STRING,payment_date:DATE,amount:NUMERIC"
load gl_entries        "journal_id:STRING,line_number:INTEGER,entry_date:DATE,account_number:INTEGER,debit:NUMERIC,credit:NUMERIC,source:STRING,reference:STRING,memo:STRING"
load budget            "budget_month:DATE,account_number:INTEGER,budget_amount:NUMERIC"

echo "Done. Run the reports with: bash bigquery/run_reports.sh"
