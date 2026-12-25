-- SQLite schema: grain = one row per account per month-end snapshot.
PRAGMA foreign_keys = ON;

CREATE TABLE customers (
    customer_id INTEGER PRIMARY KEY,
    region TEXT NOT NULL
);

CREATE TABLE accounts (
    account_id INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL REFERENCES customers(customer_id),
    opened_month TEXT NOT NULL CHECK (date(opened_month, 'start of month') IS NOT NULL
                                AND date(opened_month, 'start of month') = opened_month),
    credit_limit_pence INTEGER NOT NULL CHECK (credit_limit_pence > 0)
);

CREATE TABLE monthly_statements (
    account_id INTEGER NOT NULL REFERENCES accounts(account_id),
    month TEXT NOT NULL CHECK (date(month, 'start of month') IS NOT NULL
                             AND date(month, 'start of month') = month),
    balance_pence INTEGER NOT NULL CHECK (balance_pence >= 0),
    minimum_due_pence INTEGER NOT NULL CHECK (minimum_due_pence >= 0),
    paid_pence INTEGER NOT NULL CHECK (paid_pence >= 0 AND paid_pence <= minimum_due_pence),
    days_past_due INTEGER NOT NULL CHECK (days_past_due BETWEEN 0 AND 120),
    PRIMARY KEY (account_id, month),
    CHECK (minimum_due_pence <= balance_pence)
);

CREATE INDEX idx_statements_month ON monthly_statements(month);
CREATE INDEX idx_accounts_customer ON accounts(customer_id);
