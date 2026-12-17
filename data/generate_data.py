# Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
# Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
# Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

"""
Generate a synthetic finance dataset for a fictional services company,
Lantern Ridge Services.

Every number here is made up. The data is deterministic (fixed random seed),
so anyone who runs this script gets the same CSVs.

What it builds:
  chart_of_accounts.csv  accounts with income statement mapping
  customers.csv          customer master with payment terms
  vendors.csv            vendor master with default expense account
  ar_invoices.csv        customer invoices
  ar_payments.csv        customer payments applied to invoices
  ap_bills.csv           vendor bills
  ap_payments.csv        payments made to vendors
  gl_entries.csv         general ledger (every journal balances)
  budget.csv             monthly budget by income statement account

The GL is built from the subledgers, so AR and AP aging tie to the GL
control accounts. FY2025 is closed to retained earnings on 12/31/2025.

Usage:  python data/generate_data.py
"""

import csv
import math
import random
from datetime import date, timedelta
from pathlib import Path

random.seed(2026)

OUT = Path(__file__).resolve().parent
START = date(2025, 1, 1)
END = date(2026, 11, 30)  # data cutoff; anything dated after this did not happen yet


def month_starts(start, end):
    d = date(start.year, start.month, 1)
    while d <= end:
        yield d
        d = date(d.year + (d.month // 12), d.month % 12 + 1, 1)


def month_end(d):
    nxt = date(d.year + (d.month // 12), d.month % 12 + 1, 1)
    return nxt - timedelta(days=1)


def r2(x):
    return round(x + 1e-9, 2)


MONTHS = list(month_starts(START, END))

# ---------------------------------------------------------------- accounts
# account_number, name, type, normal balance, statement, fs_line, fs_sort
ACCOUNTS = [
    (1000, "Cash - Operating", "Asset", "Debit", "Balance Sheet", "Current Assets", 10),
    (1100, "Accounts Receivable", "Asset", "Debit", "Balance Sheet", "Current Assets", 10),
    (2000, "Accounts Payable", "Liability", "Credit", "Balance Sheet", "Current Liabilities", 20),
    (3000, "Common Stock", "Equity", "Credit", "Balance Sheet", "Equity", 30),
    (3100, "Retained Earnings", "Equity", "Credit", "Balance Sheet", "Equity", 30),
    (4000, "Service Revenue", "Revenue", "Credit", "Income Statement", "Revenue", 100),
    (4100, "Administrative Fee Revenue", "Revenue", "Credit", "Income Statement", "Revenue", 100),
    (5000, "Contract Labor", "Expense", "Debit", "Income Statement", "Cost of Revenue", 200),
    (5100, "Subcontractor Costs", "Expense", "Debit", "Income Statement", "Cost of Revenue", 200),
    (6000, "Salaries and Wages", "Expense", "Debit", "Income Statement", "Operating Expenses", 400),
    (6100, "Rent", "Expense", "Debit", "Income Statement", "Operating Expenses", 400),
    (6200, "Software and Subscriptions", "Expense", "Debit", "Income Statement", "Operating Expenses", 400),
    (6300, "Professional Fees", "Expense", "Debit", "Income Statement", "Operating Expenses", 400),
    (6400, "Marketing", "Expense", "Debit", "Income Statement", "Operating Expenses", 400),
    (7000, "Interest Income", "Revenue", "Credit", "Income Statement", "Other Income (Expense)", 600),
    (7100, "Bank Fees", "Expense", "Debit", "Income Statement", "Other Income (Expense)", 600),
]
PL_ACCOUNTS = [a[0] for a in ACCOUNTS if a[4] == "Income Statement"]

# ---------------------------------------------------------------- customers
# name, terms, size (share of revenue weight), payer profile
CUSTOMERS = [
    ("Bluefin Logistics", 30, 1.6, "prompt"),
    ("Cedar Hollow Health", 45, 1.4, "slow"),
    ("Granite Peak Builders", 30, 1.2, "prompt"),
    ("Kestrel Media Group", 30, 0.6, "average"),
    ("Marlow and Finch Retail", 30, 0.9, "average"),
    ("Northgate Property Management", 30, 1.1, "prompt"),
    ("Oakline Manufacturing", 45, 1.5, "average"),
    ("Pinecrest Academy", 30, 0.7, "slow"),
    ("Riverbend Hospitality", 30, 1.0, "average"),
    ("Silverline Events", 15, 0.5, "problem"),
    ("Tidewater Marine", 30, 0.8, "prompt"),
    ("Willow Lane Senior Living", 45, 1.2, "slow"),
]
PAYER_DELAY = {  # days paid after due date
    "prompt": (-7, 5),
    "average": (-2, 20),
    "slow": (10, 55),
    "problem": (35, 120),
}

# ---------------------------------------------------------------- vendors
# name, terms, default expense account
VENDORS = [
    ("Summit Staffing Partners", 30, 5000),
    ("ProCrew Labor Co", 15, 5000),
    ("Atlas Field Services", 30, 5100),
    ("Brightway Properties", 0, 6100),
    ("CloudLedger Software", 30, 6200),
    ("Teamflow Apps", 30, 6200),
    ("Hale and Morrow CPAs", 30, 6300),
    ("Clearview Legal Group", 30, 6300),
    ("Spark Digital Marketing", 30, 6400),
]
VENDOR_ID = {v[0]: i + 1 for i, v in enumerate(VENDORS)}


def revenue_trend(m_index, month_num):
    """Planned monthly revenue: ~1.4% monthly growth with mild seasonality."""
    base = 420_000 * (1.014 ** m_index)
    season = 1 + 0.06 * math.sin((month_num - 3) / 12 * 2 * math.pi)
    return base * season


# ---------------------------------------------------------------- GL helper
gl_rows = []
_journal = [0]


def post(entry_date, source, reference, memo, lines):
    """lines: list of (account, debit, credit). Must balance."""
    dr = r2(sum(l[1] for l in lines))
    cr = r2(sum(l[2] for l in lines))
    assert abs(dr - cr) < 0.005, (source, reference, dr, cr)
    _journal[0] += 1
    for i, (acct, d, c) in enumerate(lines, start=1):
        gl_rows.append([
            f"JE{_journal[0]:06d}", i, entry_date.isoformat(), acct,
            f"{r2(d):.2f}", f"{r2(c):.2f}", source, reference, memo,
        ])


# Opening capital
post(START, "OPENING", "OPEN-2025", "Opening capital contribution",
     [(1000, 600_000, 0), (3000, 0, 600_000)])

# ---------------------------------------------------------------- AR
ar_invoices, ar_payments = [], []
inv_no, pay_no = 10000, 50000
weight_total = sum(c[2] for c in CUSTOMERS)

monthly_actual_revenue = {}
for mi, m in enumerate(MONTHS):
    month_target = revenue_trend(mi, m.month) * random.uniform(0.93, 1.07)
    month_rev = 0.0
    for ci, (cname, terms, size, profile) in enumerate(CUSTOMERS, start=1):
        cust_share = month_target * size / weight_total * random.uniform(0.85, 1.15)
        n_inv = random.choice([1, 2, 2, 3])
        splits = [random.random() + 0.3 for _ in range(n_inv)]
        for s in splits:
            amount = r2(cust_share * s / sum(splits))
            inv_date = m + timedelta(days=random.randint(0, month_end(m).day - 1))
            if inv_date > END:
                continue
            inv_no += 1
            inv_id = f"INV-{inv_no}"
            due = inv_date + timedelta(days=terms)
            ar_invoices.append([inv_id, ci, inv_date.isoformat(), due.isoformat(), f"{amount:.2f}"])
            month_rev += amount
            admin_fee = r2(amount * 0.10)
            post(inv_date, "AR", inv_id, f"Invoice to {cname}",
                 [(1100, amount, 0), (4000, 0, amount - admin_fee), (4100, 0, admin_fee)])

            # collections
            lo, hi = PAYER_DELAY[profile]
            pay_date = due + timedelta(days=random.randint(lo, hi))
            pay_date = max(pay_date, inv_date + timedelta(days=3))
            if random.random() < 0.10:  # partial payment, remainder later
                first = r2(amount * random.uniform(0.4, 0.8))
                chunks = [(pay_date, first),
                          (pay_date + timedelta(days=random.randint(20, 75)), r2(amount - first))]
            else:
                chunks = [(pay_date, amount)]
            for pdate, pamt in chunks:
                if pdate > END:
                    continue
                pay_no += 1
                pid = f"RCPT-{pay_no}"
                ar_payments.append([pid, inv_id, pdate.isoformat(), f"{pamt:.2f}"])
                post(pdate, "CASH_RECEIPT", pid, f"Payment from {cname} on {inv_id}",
                     [(1000, pamt, 0), (1100, 0, pamt)])
    monthly_actual_revenue[m] = month_rev

# ---------------------------------------------------------------- AP
ap_bills, ap_payments = [], []
bill_no, chk_no = 0, 7000


def add_bill(vendor, bill_date, amount, memo, account=None):
    global bill_no, chk_no
    if bill_date > END:
        return
    vname, terms, default_acct = vendor
    acct = account or default_acct
    bill_no += 1
    bill_id = f"BILL-{bill_no:05d}"
    due = bill_date + timedelta(days=terms)
    amount = r2(amount)
    ap_bills.append([bill_id, VENDOR_ID[vname], bill_date.isoformat(), due.isoformat(),
                     f"{amount:.2f}", acct, memo])
    post(bill_date, "AP", bill_id, f"{vname}: {memo}", [(acct, amount, 0), (2000, 0, amount)])
    # pay on a weekly check run near the due date; some paid late
    pay_date = due + timedelta(days=random.choice([-3, -1, 0, 2, 4, 6, 12, 25]))
    if random.random() < 0.12:  # held for approval, dispute, or missing paperwork
        pay_date += timedelta(days=random.randint(35, 110))
    # Late 2026: Atlas bills held pending lien waivers, Clearview invoices in dispute.
    # These are still open at the data cutoff so AP aging has past-due balances.
    if vname in ("Atlas Field Services", "Clearview Legal Group") and date(2026, 8, 1) <= bill_date <= date(2026, 10, 31):
        pay_date = END + timedelta(days=30)
    pay_date = max(pay_date, bill_date)
    if pay_date <= END:
        chk_no += 1
        cid = f"CHK-{chk_no}"
        ap_payments.append([cid, bill_id, pay_date.isoformat(), f"{amount:.2f}"])
        post(pay_date, "CASH_DISBURSEMENT", cid, f"Payment to {vname} on {bill_id}",
             [(2000, amount, 0), (1000, 0, amount)])


V = {v[0]: v for v in VENDORS}
for mi, m in enumerate(MONTHS):
    rev = monthly_actual_revenue[m]
    me = month_end(m)
    # cost of revenue tracks revenue
    labor = rev * random.uniform(0.50, 0.55)
    add_bill(V["Summit Staffing Partners"], m + timedelta(days=14), labor * 0.6, "Contract labor, 1st half")
    add_bill(V["ProCrew Labor Co"], me, labor * 0.4, "Contract labor, 2nd half")
    add_bill(V["Atlas Field Services"], me, rev * random.uniform(0.05, 0.08), "Subcontracted field work")
    # fixed and semi-fixed overhead
    add_bill(V["Brightway Properties"], m, 14_500 if m.year == 2025 else 15_225, "Monthly office rent")
    add_bill(V["CloudLedger Software"], m + timedelta(days=4), 4_800 + 60 * mi, "ERP subscription")
    add_bill(V["Teamflow Apps"], m + timedelta(days=9), random.uniform(1_400, 2_100), "Collaboration tools")
    if m.month in (1, 4, 7, 10):
        add_bill(V["Hale and Morrow CPAs"], m + timedelta(days=19), random.uniform(9_000, 14_000), "Quarterly accounting and tax")
    if random.random() < 0.35:
        add_bill(V["Clearview Legal Group"], m + timedelta(days=random.randint(5, 25)),
                 random.uniform(2_500, 11_000), "Legal services")
    mkt = 6_000 if m.month not in (3, 9) else 18_000  # spring and fall campaigns
    add_bill(V["Spark Digital Marketing"], m + timedelta(days=2), mkt * random.uniform(0.9, 1.2), "Digital marketing")

    # payroll paid directly from cash (not through AP)
    payroll = (58_000 if m.year == 2025 else 64_000) * random.uniform(0.98, 1.03)
    for d in (m + timedelta(days=14), me):
        if d <= END:
            post(d, "PAYROLL", f"PR-{d.isoformat()}", "Semi-monthly payroll",
                 [(6000, r2(payroll / 2), 0), (1000, 0, r2(payroll / 2))])
    # bank activity
    if me <= END:
        interest = r2(random.uniform(400, 900))
        fees = r2(random.uniform(150, 320))
        post(me, "BANK", f"BANK-{me.isoformat()}", "Interest earned",
             [(1000, interest, 0), (7000, 0, interest)])
        post(me, "BANK", f"FEE-{me.isoformat()}", "Bank service charges",
             [(7100, fees, 0), (1000, 0, fees)])

# ---------------------------------------------------------------- FY2025 close
close_date = date(2025, 12, 31)
balances = {a: 0.0 for a in PL_ACCOUNTS}
for row in gl_rows:
    acct = row[3]
    if acct in balances and row[2] <= close_date.isoformat():
        balances[acct] += float(row[4]) - float(row[5])
close_lines = []
net = 0.0
for acct, bal in balances.items():
    bal = r2(bal)
    if bal > 0:
        close_lines.append((acct, 0, bal))
    elif bal < 0:
        close_lines.append((acct, -bal, 0))
    net += bal
net = r2(net)  # debit-positive: negative means profit
close_lines.append((3100, 0, -net) if net < 0 else (3100, net, 0))
post(close_date, "CLOSE", "CLOSE-FY2025", "Close FY2025 income statement to retained earnings", close_lines)

# ---------------------------------------------------------------- budget
budget_rows = []
for mi, m in enumerate(MONTHS):
    plan_rev = revenue_trend(mi, m.month) * 1.03  # plan was a bit optimistic
    plan = {
        4000: plan_rev * 0.90,
        4100: plan_rev * 0.10,
        5000: plan_rev * 0.52,
        5100: plan_rev * 0.06,
        6000: 58_000 if m.year == 2025 else 63_000,
        6100: 14_500 if m.year == 2025 else 15_225,
        6200: 6_500 if m.year == 2025 else 7_400,
        6300: (13_000 if m.month in (1, 4, 7, 10) else 0) + 3_000,
        6400: 15_000 if m.month in (3, 9) else 7_000,
        7000: 500,
        7100: 250,
    }
    for acct in PL_ACCOUNTS:
        budget_rows.append([m.isoformat(), acct, f"{r2(plan[acct]):.2f}"])


# ---------------------------------------------------------------- write CSVs
def write(name, header, rows):
    with open(OUT / name, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)
    print(f"  {name:<24} {len(rows):>6} rows")


print("Writing CSVs to", OUT)
write("chart_of_accounts.csv",
      ["account_number", "account_name", "account_type", "normal_balance", "statement", "fs_line", "fs_sort"],
      ACCOUNTS)
write("customers.csv", ["customer_id", "customer_name", "payment_terms_days"],
      [[i + 1, c[0], c[1]] for i, c in enumerate(CUSTOMERS)])
write("vendors.csv", ["vendor_id", "vendor_name", "payment_terms_days", "default_expense_account"],
      [[i + 1, v[0], v[1], v[2]] for i, v in enumerate(VENDORS)])
write("ar_invoices.csv", ["invoice_id", "customer_id", "invoice_date", "due_date", "amount"],
      sorted(ar_invoices, key=lambda r: (r[2], r[0])))
write("ar_payments.csv", ["payment_id", "invoice_id", "payment_date", "amount"],
      sorted(ar_payments, key=lambda r: (r[2], r[0])))
write("ap_bills.csv", ["bill_id", "vendor_id", "bill_date", "due_date", "amount", "expense_account", "memo"],
      sorted(ap_bills, key=lambda r: (r[2], r[0])))
write("ap_payments.csv", ["payment_id", "bill_id", "payment_date", "amount"],
      sorted(ap_payments, key=lambda r: (r[2], r[0])))
write("gl_entries.csv",
      ["journal_id", "line_number", "entry_date", "account_number", "debit", "credit", "source", "reference", "memo"],
      gl_rows)
write("budget.csv", ["budget_month", "account_number", "budget_amount"], budget_rows)
