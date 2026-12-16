# Enterprise MCP Tool Server Integration

A **Choreo Labs Integrator 5.1** (Ballerina `2201.14.2`) **Streamable HTTP Model Context Protocol (MCP)** server exposing **8 read-only enterprise tools** over `POST /mcp` on port `9091`.

Every tool call mediates through the **ESB Gateway (`:8290/esb/v1`)** rather than querying databases directly — enforcing clean separation between AI agents and legacy core backends.

---

## Integration Overview

- **Listener:** `mcp:StreamableHttpListener` on port `9091` (`/mcp`)
- **Downstream Connection:** `http:Client esbClient` -> `http://esb-gateway:8290/esb/v1`
- **Security Posture:** **Strictly read-only.** Zero state-changing writes exist on the MCP bus; all mutations are gated behind Human-in-the-Loop (HITL) tools in `ai_agent`.
- **Backing Dataset:** 5,600+ seeded PostgreSQL 18 records across Customers, Payments, ERP Inventory & Orders, SME Lending, and Insurance.

---

## Exposed MCP Tools (`8` `@mcp:Tool` Endpoints)

| # | Tool Name | Mediated ESB Endpoint | Purpose |
|---:|---|---|---|
| 1 | `searchCustomers` | `GET /esb/v1/customers/search` | Search 800 enterprise customers by ID, name, business, city, or segment |
| 2 | `getPaymentWalletAndTransactions` | `GET /esb/v1/payments/customers/{id}` | Retrieve wallet KYC tier, balance, merchant turnover, and recent transactions |
| 3 | `getFlaggedPaymentsQueue` | `GET /esb/v1/payments/flagged` | List open `PENDING_SETTLEMENT`, `DUPLICATE_SUSPECTED`, and `CLEARING_TIMEOUT` items |
| 4 | `getErpInventoryAlerts` | `GET /esb/v1/erp/inventory/alerts` | Fetch `CRITICAL` and `LOW_STOCK` SKU alerts across global hubs and stores |
| 5 | `getErpPurchaseOrders` | `GET /esb/v1/erp/orders` | List ERP purchase orders filtered by status (`PENDING_PAYMENT`, `OPEN`, etc.) |
| 6 | `getBankingAndLoanProfile` | `GET /esb/v1/banking/customers/{id}` | Retrieve account balance, tenure, credit score, DSR%, consent flag, and pending loans |
| 7 | `getInsurancePolicies` | `GET /esb/v1/insurance/customers/{id}` | Retrieve active, lapsed, or pending-renewal policies, coverage, and open claims |
| 8 | `getRetailLoyaltyProfile` | `GET /esb/v1/retail/customers/{id}` | Retrieve loyalty tier, monthly visits, spend, basket size, and store alerts |

---

## Configuration (`Config.toml`)

```toml
esbBaseUrl = "http://localhost:8290/esb/v1"
```

In Docker Compose, `entrypoint.sh` generates `Config.toml` automatically from `ESB_BASE_URL`.

---

## Quick Test (Streamable HTTP JSON-RPC)

```bash
curl -s -X POST http://localhost:9091/mcp \
  -H "Content-Type: application/json" \
  -H "Accept: application/json, text/event-stream" \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'
```
