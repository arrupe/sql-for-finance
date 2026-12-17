-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- Schema for the Lantern Ridge Services sample dataset (DuckDB).
-- Run by duckdb/run_reports.py, or by hand:  duckdb finance.duckdb < duckdb/schema/create_tables.sql

CREATE OR REPLACE TABLE chart_of_accounts (
    account_number  INTEGER PRIMARY KEY,
    account_name    VARCHAR NOT NULL,
    account_type    VARCHAR NOT NULL,   -- Asset, Liability, Equity, Revenue, Expense
    normal_balance  VARCHAR NOT NULL,   -- Debit or Credit
    statement       VARCHAR NOT NULL,   -- Balance Sheet or Income Statement
    fs_line         VARCHAR NOT NULL,   -- financial statement grouping
    fs_sort         INTEGER NOT NULL    -- display order for statements
);

CREATE OR REPLACE TABLE customers (
    customer_id         INTEGER PRIMARY KEY,
    customer_name       VARCHAR NOT NULL,
    payment_terms_days  INTEGER NOT NULL
);

CREATE OR REPLACE TABLE vendors (
    vendor_id                INTEGER PRIMARY KEY,
    vendor_name              VARCHAR NOT NULL,
    payment_terms_days       INTEGER NOT NULL,
    default_expense_account  INTEGER
);

CREATE OR REPLACE TABLE ar_invoices (
    invoice_id    VARCHAR PRIMARY KEY,
    customer_id   INTEGER NOT NULL,
    invoice_date  DATE NOT NULL,
    due_date      DATE NOT NULL,
    amount        DECIMAL(14, 2) NOT NULL
);

CREATE OR REPLACE TABLE ar_payments (
    payment_id    VARCHAR PRIMARY KEY,
    invoice_id    VARCHAR NOT NULL,
    payment_date  DATE NOT NULL,
    amount        DECIMAL(14, 2) NOT NULL
);

CREATE OR REPLACE TABLE ap_bills (
    bill_id          VARCHAR PRIMARY KEY,
    vendor_id        INTEGER NOT NULL,
    bill_date        DATE NOT NULL,
    due_date         DATE NOT NULL,
    amount           DECIMAL(14, 2) NOT NULL,
    expense_account  INTEGER NOT NULL,
    memo             VARCHAR
);

CREATE OR REPLACE TABLE ap_payments (
    payment_id    VARCHAR PRIMARY KEY,
    bill_id       VARCHAR NOT NULL,
    payment_date  DATE NOT NULL,
    amount        DECIMAL(14, 2) NOT NULL
);

CREATE OR REPLACE TABLE gl_entries (
    journal_id      VARCHAR NOT NULL,
    line_number     INTEGER NOT NULL,
    entry_date      DATE NOT NULL,
    account_number  INTEGER NOT NULL,
    debit           DECIMAL(14, 2) NOT NULL,
    credit          DECIMAL(14, 2) NOT NULL,
    source          VARCHAR NOT NULL,   -- AR, AP, CASH_RECEIPT, CASH_DISBURSEMENT, PAYROLL, BANK, OPENING, CLOSE
    reference       VARCHAR,
    memo            VARCHAR,
    PRIMARY KEY (journal_id, line_number)
);

CREATE OR REPLACE TABLE budget (
    budget_month    DATE NOT NULL,      -- first day of the month
    account_number  INTEGER NOT NULL,
    budget_amount   DECIMAL(14, 2) NOT NULL,  -- positive, in the account's natural direction
    PRIMARY KEY (budget_month, account_number)
);
