"""Database pool and schema initialization for Enterprise Core Backend."""

import os
from contextlib import contextmanager
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql://choreo:choreo_demo_pass@localhost:5439/enterprise_core",
)

_pool: ConnectionPool | None = None


def get_pool() -> ConnectionPool:
    """Return or initialize the global PostgreSQL connection pool."""
    global _pool
    if _pool is None:
        _pool = ConnectionPool(
            conninfo=DATABASE_URL,
            min_size=2,
            max_size=12,
            kwargs={"row_factory": dict_row},
            open=True,
        )
    return _pool


def close_pool() -> None:
    """Close the connection pool cleanly on shutdown."""
    global _pool
    if _pool is not None:
        _pool.close()
        _pool = None


@contextmanager
def get_conn():
    """Yield a pooled PostgreSQL connection."""
    pool = get_pool()
    with pool.connection() as conn:
        yield conn


DDL_STATEMENTS = """
CREATE TABLE IF NOT EXISTS customers (
    customer_id TEXT PRIMARY KEY,
    customer_name TEXT NOT NULL,
    business_name TEXT NOT NULL,
    segment TEXT NOT NULL,
    city TEXT NOT NULL,
    phone TEXT NOT NULL,
    tax_id_masked TEXT NOT NULL,
    bank_account_id TEXT NOT NULL,
    balance_usd NUMERIC(14, 2) NOT NULL,
    account_tenure_months INTEGER NOT NULL,
    avg_monthly_inflow_usd NUMERIC(14, 2) NOT NULL,
    existing_loan_emi_usd NUMERIC(14, 2) NOT NULL,
    current_dsr_percent NUMERIC(6, 2) NOT NULL,
    credit_score INTEGER NOT NULL,
    group_data_consent BOOLEAN NOT NULL DEFAULT TRUE,
    loyalty_tier TEXT NOT NULL,
    monthly_visits INTEGER NOT NULL,
    monthly_spend_usd NUMERIC(14, 2) NOT NULL,
    avg_basket_usd NUMERIC(14, 2) NOT NULL,
    primary_store TEXT NOT NULL,
    top_categories_json JSONB NOT NULL,
    stock_or_ops_alert TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS payment_wallets (
    wallet_id TEXT PRIMARY KEY,
    customer_id TEXT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    balance_usd NUMERIC(14, 2) NOT NULL,
    kyc_tier TEXT NOT NULL,
    monthly_merchant_volume_usd NUMERIC(14, 2) NOT NULL,
    status TEXT NOT NULL DEFAULT 'ACTIVE',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS payment_transactions (
    transaction_id TEXT PRIMARY KEY,
    wallet_id TEXT NOT NULL REFERENCES payment_wallets(wallet_id) ON DELETE CASCADE,
    customer_id TEXT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    timestamp TEXT NOT NULL,
    counterparty TEXT NOT NULL,
    amount_usd NUMERIC(14, 2) NOT NULL,
    tx_type TEXT NOT NULL,
    status TEXT NOT NULL,
    note TEXT NOT NULL,
    erp_po_number TEXT,
    reconciled BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS payment_refund_tickets (
    ticket_id TEXT PRIMARY KEY,
    customer_id TEXT NOT NULL,
    transaction_id TEXT NOT NULL,
    amount_usd NUMERIC(14, 2) NOT NULL,
    reason TEXT NOT NULL,
    settlement_queue TEXT NOT NULL DEFAULT 'PAYMENTS-PRIORITY-REVERSAL',
    status TEXT NOT NULL DEFAULT 'ESCALATED',
    approved_by TEXT NOT NULL DEFAULT 'Payments Supervisor',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS erp_products (
    sku TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    brand TEXT NOT NULL,
    category TEXT NOT NULL,
    unit TEXT NOT NULL,
    unit_price_usd NUMERIC(12, 2) NOT NULL,
    supplier TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS erp_inventory (
    inventory_id TEXT PRIMARY KEY,
    sku TEXT NOT NULL REFERENCES erp_products(sku) ON DELETE CASCADE,
    location_name TEXT NOT NULL,
    city TEXT NOT NULL,
    stock_qty INTEGER NOT NULL,
    reorder_point INTEGER NOT NULL,
    status TEXT NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS erp_purchase_orders (
    po_number TEXT PRIMARY KEY,
    customer_id TEXT NOT NULL,
    supplier TEXT NOT NULL,
    store_location TEXT NOT NULL,
    sku TEXT NOT NULL REFERENCES erp_products(sku),
    quantity INTEGER NOT NULL,
    total_amount_usd NUMERIC(14, 2) NOT NULL,
    status TEXT NOT NULL,
    payment_status TEXT NOT NULL,
    linked_tx_id TEXT,
    requested_by TEXT NOT NULL,
    source_channel TEXT NOT NULL DEFAULT 'ERP_PORTAL',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS loan_applications (
    application_id TEXT PRIMARY KEY,
    customer_id TEXT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    requested_amount_usd NUMERIC(14, 2) NOT NULL,
    tenure_months INTEGER NOT NULL,
    estimated_new_emi_usd NUMERIC(14, 2) NOT NULL,
    projected_dsr_percent NUMERIC(6, 2) NOT NULL,
    purpose TEXT NOT NULL,
    status TEXT NOT NULL,
    risk_tier TEXT,
    rationale TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS insurance_policies (
    policy_id TEXT PRIMARY KEY,
    customer_id TEXT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    plan_name TEXT NOT NULL,
    sum_assured_usd NUMERIC(14, 2) NOT NULL,
    premium_annual_usd NUMERIC(14, 2) NOT NULL,
    status TEXT NOT NULL,
    open_claims TEXT NOT NULL DEFAULT 'NONE',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS customer_offers (
    offer_id TEXT PRIMARY KEY,
    customer_id TEXT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    offer_code TEXT NOT NULL,
    target_domain TEXT NOT NULL,
    offer_summary TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'ISSUED',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS action_receipts (
    receipt_id TEXT PRIMARY KEY,
    timestamp TEXT NOT NULL,
    action_type TEXT NOT NULL,
    customer_id TEXT NOT NULL,
    status TEXT NOT NULL,
    summary TEXT NOT NULL,
    details_json JSONB NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS governance_events (
    event_id TEXT PRIMARY KEY,
    timestamp TEXT NOT NULL,
    agent_id TEXT NOT NULL,
    session_id TEXT NOT NULL,
    event_type TEXT NOT NULL,
    summary TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_customers_city ON customers(city);
CREATE INDEX IF NOT EXISTS idx_customers_segment ON customers(segment);
CREATE INDEX IF NOT EXISTS idx_wallets_customer ON payment_wallets(customer_id);
CREATE INDEX IF NOT EXISTS idx_tx_customer ON payment_transactions(customer_id);
CREATE INDEX IF NOT EXISTS idx_tx_status ON payment_transactions(status);
CREATE INDEX IF NOT EXISTS idx_inv_status ON erp_inventory(status);
CREATE INDEX IF NOT EXISTS idx_po_status ON erp_purchase_orders(status);
CREATE INDEX IF NOT EXISTS idx_po_payment_status ON erp_purchase_orders(payment_status);
CREATE INDEX IF NOT EXISTS idx_loans_customer ON loan_applications(customer_id);
CREATE INDEX IF NOT EXISTS idx_loans_status ON loan_applications(status);
CREATE INDEX IF NOT EXISTS idx_policies_customer ON insurance_policies(customer_id);
"""


def init_schema() -> None:
    """Create all PostgreSQL tables and indexes if they do not exist."""
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(DDL_STATEMENTS)
        conn.commit()
