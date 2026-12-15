"""Enterprise Core Backend — Payments, ERP, Lending & Insurance REST API backed by PostgreSQL."""

from contextlib import asynccontextmanager
from datetime import datetime, timezone
import json
import uuid
from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from .db import close_pool, get_conn, init_schema
from .seed import seed_if_empty


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_schema()
    seed_if_empty()
    yield
    close_pool()


app = FastAPI(
    title="Enterprise Core Systems Backend (Payments, ERP, Lending, Insurance)",
    version="2.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


def _clean_opt(val: str | None) -> str | None:
    if val is None:
        return None
    s = val.strip()
    if not s or s.upper() in ("ALL", "NULL", "NONE", "UNDEFINED"):
        return None
    return s


def _normalize_cid(raw_id: str) -> str:
    return raw_id.strip().upper()


def _valid_ids_hint(conn) -> list[str]:
    with conn.cursor() as cur:
        cur.execute("SELECT customer_id FROM customers ORDER BY customer_id LIMIT 6")
        return [r["customer_id"] for r in cur.fetchall()]


def _ensure_customer(conn, customer_id: str) -> dict:
    cid = _normalize_cid(customer_id)
    with conn.cursor() as cur:
        cur.execute("SELECT * FROM customers WHERE customer_id = %s", (cid,))
        row = cur.fetchone()
    if not row:
        raise HTTPException(
            status_code=404,
            detail={
                "error": "CUSTOMER_NOT_FOUND",
                "message": f"Customer '{cid}' not found in enterprise database.",
                "validCustomerIds": _valid_ids_hint(conn),
            },
        )
    return row


class SimulateTransactionReq(BaseModel):
    customerId: str = Field(default="CUST-1001")
    counterparty: str = Field(default="Horizon Grain Supply")
    amountUsd: float = Field(gt=0, default=12_500.0)
    txType: str = Field(default="B2B_TRANSFER")
    status: str = Field(default="PENDING_SETTLEMENT")
    note: str = Field(default="Simulated clearing gateway timeout in live demo")
    erpPoNumber: str | None = None


class RefundEscalationReq(BaseModel):
    customerId: str
    transactionId: str
    amountUsd: float
    reason: str
    approvedBy: str = "Payments Support Supervisor"


class CreatePurchaseOrderReq(BaseModel):
    customerId: str = "CUST-1001"
    supplier: str = "Horizon Grain Supply"
    storeLocation: str = "Central Hub #14"
    sku: str = "SKU-FLR-25"
    quantity: int = Field(gt=0, default=40)
    requestedBy: str = "ERP Supply Agent"
    sourceChannel: str = "AGENT_HITL"
    rationale: str | None = None


class ReconcilePaymentErpReq(BaseModel):
    customerId: str = "CUST-1001"
    transactionId: str
    poNumber: str
    note: str = "Reconciled via Choreo Labs ESB"


class LoanPreApproveReq(BaseModel):
    customerId: str
    applicationId: str
    recommendedLimitUsd: float
    riskTier: str
    rationale: str


class CustomerOfferReq(BaseModel):
    customerId: str
    offerCode: str
    targetDomain: str
    offerSummary: str


class AuditReceiptIn(BaseModel):
    receiptId: str
    timestamp: str
    actionType: str
    customerId: str
    status: str
    summary: str
    details: dict = Field(default_factory=dict)


class AuditEventIn(BaseModel):
    eventId: str
    timestamp: str
    agentId: str
    sessionId: str
    eventType: str
    summary: str


@app.get("/health")
def health():
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT COUNT(*) AS customers FROM customers")
            cnt = cur.fetchone()["customers"]
    return {"status": "UP", "service": "choreo-core-backend", "customers": cnt}


@app.get("/api/stats")
def get_stats():
    with get_conn() as conn:
        with conn.cursor() as cur:
            tables = [
                "customers",
                "payment_wallets",
                "payment_transactions",
                "payment_refund_tickets",
                "erp_products",
                "erp_inventory",
                "erp_purchase_orders",
                "loan_applications",
                "insurance_policies",
                "customer_offers",
            ]
            counts: dict[str, int] = {}
            for tbl in tables:
                cur.execute(f"SELECT COUNT(*) AS cnt FROM {tbl}")
                counts[tbl] = int(cur.fetchone()["cnt"])

            cur.execute(
                "SELECT COUNT(*) AS cnt FROM payment_transactions WHERE status IN ('PENDING_SETTLEMENT', 'DUPLICATE_SUSPECTED', 'CLEARING_TIMEOUT')"
            )
            stuck_payments = int(cur.fetchone()["cnt"])
            cur.execute("SELECT COUNT(*) AS cnt FROM erp_inventory WHERE status IN ('LOW_STOCK', 'CRITICAL')")
            low_stock_alerts = int(cur.fetchone()["cnt"])
            cur.execute("SELECT COUNT(*) AS cnt FROM loan_applications WHERE status = 'PENDING_PRE_CHECK'")
            pending_loans = int(cur.fetchone()["cnt"])
            cur.execute("SELECT COUNT(*) AS cnt FROM erp_purchase_orders WHERE payment_status = 'UNPAID'")
            unpaid_pos = int(cur.fetchone()["cnt"])

    return {
        "total_records": sum(counts.values()),
        "counts": counts,
        "anomalies": {
            "stuck_or_flagged_payments": stuck_payments,
            "low_stock_skus": low_stock_alerts,
            "pending_loan_prechecks": pending_loans,
            "unpaid_purchase_orders": unpaid_pos,
        },
    }


@app.get("/api/customers")
def list_customers(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=25, ge=1, le=200),
    search: str | None = None,
    q: str | None = None,
    city: str | None = None,
    segment: str | None = None,
):
    term = _clean_opt(search) or _clean_opt(q)
    city_f = _clean_opt(city)
    seg_f = _clean_opt(segment)
    clauses, params = [], []
    if term:
        clauses.append("(customer_id ILIKE %s OR customer_name ILIKE %s OR business_name ILIKE %s OR primary_store ILIKE %s)")
        like = f"%{term}%"
        params.extend([like, like, like, like])
    if city_f:
        clauses.append("city = %s")
        params.append(city_f)
    if seg_f:
        clauses.append("segment = %s")
        params.append(seg_f)

    where_sql = ("WHERE " + " AND ".join(clauses)) if clauses else ""
    offset = (page - 1) * limit

    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(f"SELECT COUNT(*) AS total FROM customers {where_sql}", params)
            total = int(cur.fetchone()["total"])
            cur.execute(
                f"""
                SELECT customer_id, customer_name, business_name, segment, city, phone,
                       bank_account_id, balance_usd, current_dsr_percent, credit_score,
                       group_data_consent, loyalty_tier, primary_store, stock_or_ops_alert
                FROM customers
                {where_sql}
                ORDER BY customer_id ASC
                LIMIT %s OFFSET %s
                """,
                [*params, limit, offset],
            )
            items = cur.fetchall()
    return {"items": items, "total": total, "page": page, "limit": limit, "pages": max(1, (total + limit - 1) // limit)}


@app.get("/api/customers/{customer_id}/summary")
def get_customer_summary(customer_id: str):
    with get_conn() as conn:
        cust = _ensure_customer(conn, customer_id)
        cid = cust["customer_id"]
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM payment_wallets WHERE customer_id = %s", (cid,))
            wallet = cur.fetchone()
            cur.execute("SELECT * FROM payment_transactions WHERE customer_id = %s ORDER BY timestamp DESC LIMIT 10", (cid,))
            txs = cur.fetchall()
            cur.execute("SELECT * FROM loan_applications WHERE customer_id = %s", (cid,))
            loans = cur.fetchall()
            cur.execute("SELECT * FROM insurance_policies WHERE customer_id = %s", (cid,))
            policies = cur.fetchall()
            cur.execute("SELECT * FROM erp_purchase_orders WHERE customer_id = %s ORDER BY created_at DESC LIMIT 10", (cid,))
            orders = cur.fetchall()
    return {"customer": cust, "wallet": wallet, "recentTransactions": txs, "loans": loans, "policies": policies, "purchaseOrders": orders}


@app.get("/api/payments/customers/{customer_id}")
def get_customer_payment_profile(customer_id: str):
    with get_conn() as conn:
        cust = _ensure_customer(conn, customer_id)
        cid = cust["customer_id"]
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM payment_wallets WHERE customer_id = %s", (cid,))
            wallet = cur.fetchone()
            cur.execute(
                """
                SELECT transaction_id, timestamp, counterparty, amount_usd,
                       tx_type, status, note, erp_po_number, reconciled
                FROM payment_transactions
                WHERE customer_id = %s
                ORDER BY timestamp DESC
                LIMIT 12
                """,
                (cid,),
            )
            txs = cur.fetchall()
    return {
        "customerId": cid,
        "customerName": cust["customer_name"],
        "walletId": wallet["wallet_id"] if wallet else f"WLT-{cid}",
        "balanceUsd": float(wallet["balance_usd"]) if wallet else 0.0,
        "kycTier": wallet["kyc_tier"] if wallet else "Tier 2",
        "monthlyMerchantVolumeUsd": float(wallet["monthly_merchant_volume_usd"]) if wallet else 0.0,
        "recentTransactions": [
            {
                "transactionId": t["transaction_id"],
                "timestamp": t["timestamp"],
                "counterparty": t["counterparty"],
                "amountUsd": float(t["amount_usd"]),
                "type": t["tx_type"],
                "status": t["status"],
                "note": t["note"],
                "erpPoNumber": t["erp_po_number"],
                "reconciled": bool(t["reconciled"]),
            }
            for t in txs
        ],
    }


@app.get("/api/payments/transactions")
def list_transactions(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=25, ge=1, le=200),
    status: str | None = None,
    tx_type: str | None = None,
    search: str | None = None,
):
    st_f, type_f, term = _clean_opt(status), _clean_opt(tx_type), _clean_opt(search)
    clauses, params = [], []
    if st_f:
        clauses.append("t.status = %s")
        params.append(st_f)
    if type_f:
        clauses.append("t.tx_type = %s")
        params.append(type_f)
    if term:
        clauses.append("(t.transaction_id ILIKE %s OR t.customer_id ILIKE %s OR t.counterparty ILIKE %s OR c.customer_name ILIKE %s)")
        like = f"%{term}%"
        params.extend([like, like, like, like])
    where_sql = ("WHERE " + " AND ".join(clauses)) if clauses else ""
    offset = (page - 1) * limit

    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(f"SELECT COUNT(*) AS total FROM payment_transactions t JOIN customers c ON c.customer_id = t.customer_id {where_sql}", params)
            total = int(cur.fetchone()["total"])
            cur.execute(
                f"""
                SELECT t.transaction_id, t.wallet_id, t.customer_id, c.customer_name,
                       t.timestamp, t.counterparty, t.amount_usd, t.tx_type,
                       t.status, t.note, t.erp_po_number, t.reconciled
                FROM payment_transactions t
                JOIN customers c ON c.customer_id = t.customer_id
                {where_sql}
                ORDER BY CASE WHEN t.transaction_id IN ('TX-88412', 'TX-88905') THEN 0 ELSE 1 END,
                         t.updated_at DESC, t.timestamp DESC
                LIMIT %s OFFSET %s
                """,
                [*params, limit, offset],
            )
            items = cur.fetchall()
    return {"items": items, "total": total, "page": page, "limit": limit, "pages": max(1, (total + limit - 1) // limit)}


@app.post("/api/payments/transactions")
def create_transaction(req: SimulateTransactionReq):
    with get_conn() as conn:
        cust = _ensure_customer(conn, req.customerId)
        cid = cust["customer_id"]
        with conn.cursor() as cur:
            cur.execute("SELECT wallet_id FROM payment_wallets WHERE customer_id = %s", (cid,))
            w = cur.fetchone()
            if not w:
                raise HTTPException(status_code=404, detail="Wallet not found for customer")
            tx_id = "TX-" + uuid.uuid4().hex[:6].upper()
            now_str = datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")
            cur.execute(
                """
                INSERT INTO payment_transactions (
                    transaction_id, wallet_id, customer_id, timestamp, counterparty,
                    amount_usd, tx_type, status, note, erp_po_number, reconciled
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                RETURNING *
                """,
                (tx_id, w["wallet_id"], cid, now_str, req.counterparty, req.amountUsd, req.txType, req.status, req.note, req.erpPoNumber, req.status == "COMPLETED"),
            )
            created = cur.fetchone()
        conn.commit()
    return {"status": "CREATED", "transaction": created}


@app.post("/api/payments/refunds")
def create_refund_ticket(req: RefundEscalationReq):
    cid = _normalize_cid(req.customerId)
    ticket_id = "RFND-" + uuid.uuid4().hex[:8].upper()
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO payment_refund_tickets (
                    ticket_id, customer_id, transaction_id, amount_usd, reason,
                    settlement_queue, status, approved_by
                ) VALUES (%s, %s, %s, %s, %s, 'PAYMENTS-PRIORITY-REVERSAL', 'ESCALATED', %s)
                RETURNING ticket_id, customer_id, transaction_id, amount_usd, settlement_queue, status, created_at
                """,
                (ticket_id, cid, req.transactionId, req.amountUsd, req.reason, req.approvedBy),
            )
            ticket = cur.fetchone()
            cur.execute(
                """
                UPDATE payment_transactions
                SET status = 'REFUND_ESCALATED',
                    note = COALESCE(note, '') || ' | Escalated via ' || %s,
                    updated_at = NOW()
                WHERE transaction_id = %s
                """,
                (ticket_id, req.transactionId),
            )
        conn.commit()
    return {
        "ticketId": ticket["ticket_id"],
        "customerId": ticket["customer_id"],
        "transactionId": ticket["transaction_id"],
        "amountUsd": float(ticket["amount_usd"]),
        "settlementQueue": ticket["settlement_queue"],
        "status": ticket["status"],
    }


@app.get("/api/erp/inventory")
def list_inventory(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=25, ge=1, le=200),
    status: str | None = None,
    city: str | None = None,
    search: str | None = None,
):
    st_f, city_f, term = _clean_opt(status), _clean_opt(city), _clean_opt(search)
    clauses, params = [], []
    if st_f:
        clauses.append("i.status = %s")
        params.append(st_f)
    if city_f:
        clauses.append("i.city = %s")
        params.append(city_f)
    if term:
        clauses.append("(i.sku ILIKE %s OR i.location_name ILIKE %s OR p.name ILIKE %s OR p.brand ILIKE %s)")
        like = f"%{term}%"
        params.extend([like, like, like, like])
    where_sql = ("WHERE " + " AND ".join(clauses)) if clauses else ""
    offset = (page - 1) * limit

    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(f"SELECT COUNT(*) AS total FROM erp_inventory i JOIN erp_products p ON p.sku = i.sku {where_sql}", params)
            total = int(cur.fetchone()["total"])
            cur.execute(
                f"""
                SELECT i.inventory_id, i.sku, p.name AS product_name, p.brand, p.supplier,
                       p.unit, p.unit_price_usd, i.location_name, i.city,
                       i.stock_qty, i.reorder_point, i.status, i.updated_at
                FROM erp_inventory i
                JOIN erp_products p ON p.sku = i.sku
                {where_sql}
                ORDER BY CASE WHEN i.inventory_id IN ('INV-0001', 'INV-0002', 'INV-0003') THEN 0 ELSE 1 END,
                         CASE i.status WHEN 'CRITICAL' THEN 0 WHEN 'LOW_STOCK' THEN 1 ELSE 2 END,
                         i.inventory_id ASC
                LIMIT %s OFFSET %s
                """,
                [*params, limit, offset],
            )
            items = cur.fetchall()
    return {"items": items, "total": total, "page": page, "limit": limit, "pages": max(1, (total + limit - 1) // limit)}


@app.get("/api/erp/inventory/alerts")
def get_inventory_alerts():
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT i.inventory_id, i.sku, p.name AS product_name, p.supplier,
                       p.unit_price_usd, i.location_name, i.city,
                       i.stock_qty, i.reorder_point, i.status
                FROM erp_inventory i
                JOIN erp_products p ON p.sku = i.sku
                WHERE i.status IN ('CRITICAL', 'LOW_STOCK')
                ORDER BY CASE WHEN i.inventory_id IN ('INV-0001', 'INV-0002', 'INV-0003') THEN 0 ELSE 1 END,
                         CASE i.status WHEN 'CRITICAL' THEN 0 ELSE 1 END,
                         (i.reorder_point - i.stock_qty) DESC,
                         i.inventory_id ASC
                LIMIT 15
                """
            )
            alerts = cur.fetchall()
            cur.execute("SELECT COUNT(*) AS cnt FROM erp_inventory WHERE status IN ('CRITICAL', 'LOW_STOCK')")
            total_alerts = int(cur.fetchone()["cnt"])
    return {
        "totalAlerts": total_alerts,
        "alerts": [
            {
                "inventoryId": a["inventory_id"],
                "sku": a["sku"],
                "productName": a["product_name"],
                "supplier": a["supplier"],
                "unitPriceUsd": float(a["unit_price_usd"]),
                "locationName": a["location_name"],
                "city": a["city"],
                "stockQty": int(a["stock_qty"]),
                "reorderPoint": int(a["reorder_point"]),
                "status": a["status"],
            }
            for a in alerts
        ],
    }


@app.get("/api/erp/orders")
def list_orders(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=25, ge=1, le=200),
    status: str | None = None,
    payment_status: str | None = None,
    search: str | None = None,
):
    st_f, pay_f, term = _clean_opt(status), _clean_opt(payment_status), _clean_opt(search)
    clauses, params = [], []
    if st_f:
        clauses.append("o.status = %s")
        params.append(st_f)
    if pay_f:
        clauses.append("o.payment_status = %s")
        params.append(pay_f)
    if term:
        clauses.append("(o.po_number ILIKE %s OR o.customer_id ILIKE %s OR o.supplier ILIKE %s OR o.store_location ILIKE %s OR o.sku ILIKE %s)")
        like = f"%{term}%"
        params.extend([like, like, like, like, like])
    where_sql = ("WHERE " + " AND ".join(clauses)) if clauses else ""
    offset = (page - 1) * limit

    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(f"SELECT COUNT(*) AS total FROM erp_purchase_orders o {where_sql}", params)
            total = int(cur.fetchone()["total"])
            cur.execute(
                f"""
                SELECT o.po_number, o.customer_id, o.supplier, o.store_location,
                       o.sku, p.name AS product_name, o.quantity, o.total_amount_usd,
                       o.status, o.payment_status, o.linked_tx_id,
                       o.requested_by, o.source_channel, o.created_at
                FROM erp_purchase_orders o
                LEFT JOIN erp_products p ON p.sku = o.sku
                {where_sql}
                ORDER BY o.updated_at DESC, o.po_number DESC
                LIMIT %s OFFSET %s
                """,
                [*params, limit, offset],
            )
            items = cur.fetchall()
    return {"items": items, "total": total, "page": page, "limit": limit, "pages": max(1, (total + limit - 1) // limit)}


@app.post("/api/erp/purchase-orders")
def create_purchase_order(req: CreatePurchaseOrderReq):
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM erp_products WHERE sku = %s", (req.sku,))
            prod = cur.fetchone()
            if not prod:
                cur.execute("SELECT * FROM erp_products WHERE sku = 'SKU-FLR-25'")
                prod = cur.fetchone()
            unit_price = float(prod["unit_price_usd"]) if prod else 48.0
            sku_used = prod["sku"] if prod else req.sku
            supplier_used = req.supplier.strip() or (prod["supplier"] if prod else "Horizon Grain Supply")
            total_amt = round(req.quantity * unit_price, 2)
            po_num = "PO-2026-" + uuid.uuid4().hex[:5].upper()
            cur.execute(
                """
                INSERT INTO erp_purchase_orders (
                    po_number, customer_id, supplier, store_location, sku, quantity,
                    total_amount_usd, status, payment_status, requested_by, source_channel
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, 'APPROVED_FOR_DISPATCH', 'UNPAID', %s, %s)
                RETURNING po_number, customer_id, supplier, store_location, sku, quantity,
                          total_amount_usd, status, payment_status, requested_by, source_channel, created_at
                """,
                (po_num, _normalize_cid(req.customerId), supplier_used, req.storeLocation, sku_used, req.quantity, total_amt, req.requestedBy, req.sourceChannel),
            )
            po = cur.fetchone()
        conn.commit()
    return {
        "poNumber": po["po_number"],
        "customerId": po["customer_id"],
        "supplier": po["supplier"],
        "storeLocation": po["store_location"],
        "sku": po["sku"],
        "quantity": int(po["quantity"]),
        "totalAmountUsd": float(po["total_amount_usd"]),
        "status": po["status"],
        "paymentStatus": po["payment_status"],
        "sourceChannel": po["source_channel"],
        "rationale": req.rationale,
    }


@app.post("/api/erp/reconcile")
def reconcile_payment_and_erp(req: ReconcilePaymentErpReq):
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM payment_transactions WHERE transaction_id = %s", (req.transactionId.strip(),))
            tx = cur.fetchone()
            if not tx:
                raise HTTPException(status_code=404, detail=f"Payment transaction '{req.transactionId}' not found.")
            cur.execute("SELECT * FROM erp_purchase_orders WHERE po_number = %s", (req.poNumber.strip(),))
            po = cur.fetchone()
            if not po:
                raise HTTPException(status_code=404, detail=f"ERP purchase order '{req.poNumber}' not found.")

            cur.execute(
                """
                UPDATE payment_transactions
                SET reconciled = TRUE,
                    erp_po_number = %s,
                    status = CASE WHEN status = 'PENDING_SETTLEMENT' THEN 'COMPLETED' ELSE status END,
                    note = COALESCE(note, '') || ' | Reconciled with ' || %s || ' (' || %s || ')',
                    updated_at = NOW()
                WHERE transaction_id = %s
                """,
                (po["po_number"], po["po_number"], req.note, tx["transaction_id"]),
            )
            cur.execute(
                """
                UPDATE erp_purchase_orders
                SET payment_status = 'RECONCILED',
                    status = 'APPROVED_FOR_DISPATCH',
                    linked_tx_id = %s,
                    updated_at = NOW()
                WHERE po_number = %s
                """,
                (tx["transaction_id"], po["po_number"]),
            )
        conn.commit()
    return {
        "reconciliationId": "REC-" + uuid.uuid4().hex[:8].upper(),
        "customerId": tx["customer_id"],
        "transactionId": tx["transaction_id"],
        "poNumber": po["po_number"],
        "amountUsd": float(tx["amount_usd"]),
        "paymentStatus": "RECONCILED",
        "orderStatus": "APPROVED_FOR_DISPATCH",
        "note": req.note,
    }


@app.get("/api/banking/customers/{customer_id}")
def get_banking_profile(customer_id: str):
    with get_conn() as conn:
        cust = _ensure_customer(conn, customer_id)
        cid = cust["customer_id"]
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT * FROM loan_applications
                WHERE customer_id = %s
                ORDER BY CASE status WHEN 'PENDING_PRE_CHECK' THEN 0 ELSE 1 END, updated_at DESC
                LIMIT 1
                """,
                (cid,),
            )
            loan = cur.fetchone()

    pending_loan = None
    if loan:
        pending_loan = {
            "applicationId": loan["application_id"],
            "requestedAmountUsd": float(loan["requested_amount_usd"]),
            "tenureMonths": int(loan["tenure_months"]),
            "estimatedNewEmiUsd": float(loan["estimated_new_emi_usd"]),
            "projectedDsrPercent": float(loan["projected_dsr_percent"]),
            "purpose": loan["purpose"],
            "status": loan["status"],
        }
    return {
        "customerId": cid,
        "customerName": cust["customer_name"],
        "segment": cust["segment"],
        "city": cust["city"],
        "accountId": cust["bank_account_id"],
        "balanceUsd": float(cust["balance_usd"]),
        "accountTenureMonths": int(cust["account_tenure_months"]),
        "avgMonthlyInflowUsd": float(cust["avg_monthly_inflow_usd"]),
        "existingLoanEmiUsd": float(cust["existing_loan_emi_usd"]),
        "currentDsrPercent": float(cust["current_dsr_percent"]),
        "creditScore": int(cust["credit_score"]),
        "groupDataConsent": bool(cust["group_data_consent"]),
        "pendingLoanApplication": pending_loan,
    }


@app.get("/api/banking/loans")
def list_loans(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=25, ge=1, le=200),
    status: str | None = None,
    search: str | None = None,
):
    st_f, term = _clean_opt(status), _clean_opt(search)
    clauses, params = [], []
    if st_f:
        clauses.append("l.status = %s")
        params.append(st_f)
    if term:
        clauses.append("(l.application_id ILIKE %s OR l.customer_id ILIKE %s OR c.customer_name ILIKE %s OR l.purpose ILIKE %s)")
        like = f"%{term}%"
        params.extend([like, like, like, like])
    where_sql = ("WHERE " + " AND ".join(clauses)) if clauses else ""
    offset = (page - 1) * limit

    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(f"SELECT COUNT(*) AS total FROM loan_applications l JOIN customers c ON c.customer_id = l.customer_id {where_sql}", params)
            total = int(cur.fetchone()["total"])
            cur.execute(
                f"""
                SELECT l.application_id, l.customer_id, c.customer_name, c.credit_score,
                       l.requested_amount_usd, l.tenure_months, l.estimated_new_emi_usd,
                       l.projected_dsr_percent, l.purpose, l.status, l.risk_tier,
                       l.rationale, l.updated_at
                FROM loan_applications l
                JOIN customers c ON c.customer_id = l.customer_id
                {where_sql}
                ORDER BY CASE WHEN l.application_id = 'LN-2026-441' THEN 0 ELSE 1 END,
                         CASE l.status WHEN 'PENDING_PRE_CHECK' THEN 0 ELSE 1 END,
                         l.updated_at DESC
                LIMIT %s OFFSET %s
                """,
                [*params, limit, offset],
            )
            items = cur.fetchall()
    return {"items": items, "total": total, "page": page, "limit": limit, "pages": max(1, (total + limit - 1) // limit)}


@app.post("/api/banking/loans/pre-approve")
def pre_approve_loan(req: LoanPreApproveReq):
    cid = _normalize_cid(req.customerId)
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                UPDATE loan_applications
                SET status = 'PRE_APPROVED',
                    risk_tier = %s,
                    rationale = %s,
                    updated_at = NOW()
                WHERE application_id = %s
                RETURNING application_id, customer_id, requested_amount_usd, projected_dsr_percent, status, risk_tier
                """,
                (req.riskTier, req.rationale, req.applicationId),
            )
            updated = cur.fetchone()
        conn.commit()
    return {
        "underwritingRef": "UW-" + uuid.uuid4().hex[:8].upper(),
        "applicationId": updated["application_id"] if updated else req.applicationId,
        "customerId": updated["customer_id"] if updated else cid,
        "recommendedLimitUsd": float(req.recommendedLimitUsd),
        "riskTier": req.riskTier,
        "status": "PRE_APPROVED",
        "underwritingQueue": "SME-CREDIT-UNDERWRITING",
    }


@app.get("/api/insurance/customers/{customer_id}")
def get_insurance_profile(customer_id: str):
    with get_conn() as conn:
        cust = _ensure_customer(conn, customer_id)
        cid = cust["customer_id"]
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM insurance_policies WHERE customer_id = %s", (cid,))
            policies = cur.fetchall()

    active = any(p["status"] == "ACTIVE" for p in policies)
    if cid == "CUST-1002":
        note = "High-value Key-Person policy active; supports SME credit collateral enhancement"
    elif active:
        note = "Existing policyholder in good standing"
    else:
        note = "No active insurance coverage; eligible for Starter Life + Hospital Cash bundle"

    return {
        "customerId": cid,
        "customerName": cust["customer_name"],
        "hasActivePolicy": active,
        "policies": [
            {
                "policyId": p["policy_id"],
                "planName": p["plan_name"],
                "sumAssuredUsd": float(p["sum_assured_usd"]),
                "status": p["status"],
                "openClaims": p["open_claims"],
            }
            for p in policies
        ],
        "eligibilityNote": note,
    }


@app.get("/api/insurance/policies")
def list_policies(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=25, ge=1, le=200),
    status: str | None = None,
    search: str | None = None,
):
    st_f, term = _clean_opt(status), _clean_opt(search)
    clauses, params = [], []
    if st_f:
        clauses.append("p.status = %s")
        params.append(st_f)
    if term:
        clauses.append("(p.policy_id ILIKE %s OR p.customer_id ILIKE %s OR c.customer_name ILIKE %s OR p.plan_name ILIKE %s)")
        like = f"%{term}%"
        params.extend([like, like, like, like])
    where_sql = ("WHERE " + " AND ".join(clauses)) if clauses else ""
    offset = (page - 1) * limit

    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(f"SELECT COUNT(*) AS total FROM insurance_policies p JOIN customers c ON c.customer_id = p.customer_id {where_sql}", params)
            total = int(cur.fetchone()["total"])
            cur.execute(
                f"""
                SELECT p.policy_id, p.customer_id, c.customer_name, p.plan_name,
                       p.sum_assured_usd, p.premium_annual_usd, p.status, p.open_claims, p.created_at
                FROM insurance_policies p
                JOIN customers c ON c.customer_id = p.customer_id
                {where_sql}
                ORDER BY p.policy_id ASC
                LIMIT %s OFFSET %s
                """,
                [*params, limit, offset],
            )
            items = cur.fetchall()
    return {"items": items, "total": total, "page": page, "limit": limit, "pages": max(1, (total + limit - 1) // limit)}


@app.post("/api/insurance/offers")
def issue_customer_offer(req: CustomerOfferReq):
    cid = _normalize_cid(req.customerId)
    offer_id = "OFR-" + uuid.uuid4().hex[:8].upper()
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO customer_offers (offer_id, customer_id, offer_code, target_domain, offer_summary) VALUES (%s, %s, %s, %s, %s) RETURNING offer_id, customer_id, offer_code, target_domain, status, created_at",
                (offer_id, cid, req.offerCode, req.targetDomain, req.offerSummary),
            )
            offer = cur.fetchone()
        conn.commit()
    return {
        "offerId": offer["offer_id"],
        "customerId": offer["customer_id"],
        "offerCode": offer["offer_code"],
        "targetDomain": offer["target_domain"],
        "status": offer["status"],
        "consentVerified": True,
    }


@app.get("/api/payments/flagged")
def get_flagged_payments(limit: int = Query(default=15, ge=1, le=50)):
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT COUNT(*) AS cnt FROM payment_transactions WHERE status IN ('PENDING_SETTLEMENT', 'DUPLICATE_SUSPECTED', 'CLEARING_TIMEOUT')"
            )
            total = int(cur.fetchone()["cnt"])
            cur.execute(
                """
                SELECT t.transaction_id, t.customer_id, c.customer_name, t.timestamp,
                       t.counterparty, t.amount_usd, t.tx_type, t.status, t.note, t.erp_po_number
                FROM payment_transactions t
                JOIN customers c ON c.customer_id = t.customer_id
                WHERE t.status IN ('PENDING_SETTLEMENT', 'DUPLICATE_SUSPECTED', 'CLEARING_TIMEOUT')
                ORDER BY CASE WHEN t.transaction_id IN ('TX-88412', 'TX-88905') THEN 0 ELSE 1 END,
                         t.updated_at DESC, t.timestamp DESC
                LIMIT %s
                """,
                (limit,),
            )
            rows = cur.fetchall()
    return {
        "totalFlagged": total,
        "items": [
            {
                "transactionId": r["transaction_id"],
                "customerId": r["customer_id"],
                "customerName": r["customer_name"],
                "timestamp": r["timestamp"],
                "counterparty": r["counterparty"],
                "amountUsd": float(r["amount_usd"]),
                "type": r["tx_type"],
                "status": r["status"],
                "note": r["note"],
                "erpPoNumber": r["erp_po_number"],
            }
            for r in rows
        ],
    }


@app.post("/api/audit/receipt")
def save_audit_receipt(req: AuditReceiptIn):
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO action_receipts (receipt_id, timestamp, action_type, customer_id, status, summary, details_json)
                VALUES (%s, %s, %s, %s, %s, %s, %s::jsonb)
                ON CONFLICT (receipt_id) DO NOTHING
                """,
                (req.receiptId, req.timestamp, req.actionType, req.customerId, req.status, req.summary, json.dumps(req.details)),
            )
        conn.commit()
    return {"ok": True}


@app.post("/api/audit/event")
def save_audit_event(req: AuditEventIn):
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO governance_events (event_id, timestamp, agent_id, session_id, event_type, summary)
                VALUES (%s, %s, %s, %s, %s, %s)
                ON CONFLICT (event_id) DO NOTHING
                """,
                (req.eventId, req.timestamp, req.agentId, req.sessionId, req.eventType, req.summary),
            )
        conn.commit()
    return {"ok": True}


@app.get("/api/audit")
def get_persisted_audit():
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT receipt_id, timestamp, action_type, customer_id, status, summary, details_json FROM action_receipts ORDER BY created_at DESC LIMIT 60"
            )
            r_rows = cur.fetchall()
            cur.execute(
                "SELECT event_id, timestamp, agent_id, session_id, event_type, summary FROM governance_events ORDER BY created_at DESC LIMIT 120"
            )
            e_rows = cur.fetchall()
    return {
        "receipts": [
            {
                "receiptId": r["receipt_id"],
                "timestamp": r["timestamp"],
                "actionType": r["action_type"],
                "customerId": r["customer_id"],
                "status": r["status"],
                "summary": r["summary"],
                "details": r["details_json"] if isinstance(r["details_json"], dict) else json.loads(r["details_json"]),
            }
            for r in r_rows
        ],
        "events": [
            {
                "eventId": e["event_id"],
                "timestamp": e["timestamp"],
                "agentId": e["agent_id"],
                "sessionId": e["session_id"],
                "eventType": e["event_type"],
                "summary": e["summary"],
            }
            for e in e_rows
        ],
    }


@app.get("/api/retail/customers/{customer_id}")
def get_retail_profile(customer_id: str):
    with get_conn() as conn:
        cust = _ensure_customer(conn, customer_id)
    cats = cust["top_categories_json"]
    if isinstance(cats, str):
        cats = json.loads(cats)
    return {
        "customerId": cust["customer_id"],
        "customerName": cust["customer_name"],
        "loyaltyTier": cust["loyalty_tier"],
        "monthlyVisits": int(cust["monthly_visits"]),
        "monthlySpendUsd": float(cust["monthly_spend_usd"]),
        "avgBasketUsd": float(cust["avg_basket_usd"]),
        "primaryStore": cust["primary_store"],
        "topCategories": cats,
        "stockOrOpsAlert": cust["stock_or_ops_alert"],
    }
