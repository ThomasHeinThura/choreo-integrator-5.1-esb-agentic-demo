# Architecture, Integration Inventory & ICP OpenSearch Observability

A clear technical reference covering how all **9 Docker containers**, **17 ESB routes**, **8 MCP tools**, **4 AI agents**, **5,600 PostgreSQL records**, and **WSO2 ICP 2.1.0 + OpenSearch** connect end-to-end.

---

## 1. End-to-End Request Flow

![Choreo Labs Integrator 5.1 End-to-End Architecture Animation](images/architecture-flow.gif)

> Interactive HTML drawing source: [`architecture-animation.html`](architecture-animation.html)

1. **Operator / Browser** opens the React 19 Console at **`http://localhost:3000`** (`choreo-web-ui`, Nginx Alpine), which proxies `/api/*` cleanly to `ai-agent:9090`.
2. **AI Gateway Guardrails (`~1 ms`)** inspect every prompt before it leaves the runtime:
   - Blocks **Prompt Injection**, **Cyber/Fraud abuse**, and **Off-Topic / Personal / Crypto-begging** with **0 LLM calls**.
   - Masks **Card numbers, Tax IDs, Emails, and International/Local Phone numbers** before sending prompts to the LLM.
   - Audits every **LLM reply** before returning it to the browser and logs all governance events to PostgreSQL.
3. **Read Path (`MCP → ESB → Core API → PostgreSQL`):** Every read tool invoked by an agent calls the Streamable HTTP **MCP Server (`:9091/mcp`)**, which routes through **Apache Synapse ESB (`:8290/esb/v1/*`)** to the **Core Backend (`:8080`)** and **PostgreSQL 18 (`:5439`)**.
4. **Write Path (`Durable HITL Gate`):** Every write tool (`requiresApproval: true`) pauses automatically until a human clicks **Approve & Execute via ESB**, then commits through the ESB and persists an immutable receipt in PostgreSQL.
5. **Legacy XML-to-JSON Path:** Raw `<PurchaseOrder>` XML enters `POST /esb/xml/purchase-order`, transforms in flight via Apache Synapse XPath + `PayloadFactory`, and creates a real ERP purchase order.
6. **Control Plane & Observability (`ICP 2.1.0 + OpenSearch + Fluent Bit`):** All 3 integration runtimes (`esb-gateway`, `mcp-server`, `ai-agent`) stream heartbeats to **`control-plane:9445`** and write structured logs + per-request metrics shipped by **Fluent Bit** into **OpenSearch (`:9200`)** — displayed live inside **WSO2 ICP (`https://localhost:9446`)**.

---

## 2. All 9 Connected Docker Containers

| # | Container | Base / Image | Port / URL | Role |
|---|---|---|---|---|
| **1** | `choreo-web-ui` | `nginx:1.27-alpine` (~50 MB) | [http://localhost:3000](http://localhost:3000) | Primary React 19 Showcase Console (proxies `/api/*` → `ai-agent:9090`) |
| **2** | `choreo-ai-agent` | `ballerina/jvm-runtime:4.0` | [http://localhost:9090](http://localhost:9090) | 4 domain AI agents, AI Gateway, HITL gates, multi-provider LLM client, ICP bridge, `ballerinax/metrics.logs` |
| **3** | `choreo-mcp-server` | `ballerina/jvm-runtime:4.0` | `http://localhost:9091/mcp` | Streamable HTTP MCP Server exposing 8 read-only tools + ICP bridge + `ballerinax/metrics.logs` |
| **4** | `choreo-esb-gateway` | `wso2/wso2mi:4.7.0` | [http://localhost:8290/esb/v1/health](http://localhost:8290/esb/v1/health) | Apache Synapse ESB (17 routes + XML-to-JSON + Management API `:9164` + `SYNAPSE_ANALYTICS_DATA`) |
| **5** | `choreo-core-backend` | `python:3.12-slim` | [http://localhost:8080/docs](http://localhost:8080/docs) | Enterprise Core REST API (FastAPI); deterministically **auto-seeds 5,600 records** on first boot |
| **6** | `choreo-postgres` | `postgres:18-alpine` | `localhost:5439` | Live PostgreSQL 18 database (`5,600` seeded rows + HITL receipts & audit events) |
| **7** | `choreo-control-plane` | `wso2/wso2-integration-control-plane:2.1.0` | [https://localhost:9446](https://localhost:9446) | WSO2 ICP 2.1.0 console (`admin`/`admin`) connected to all 3 runtimes & `opensearch:9200` |
| **8** | `choreo-opensearch` | `opensearchproject/opensearch:2.19.1` | [http://localhost:9200](http://localhost:9200) | Single-node OpenSearch (`-Xms512m -Xmx512m`) storing BI + MI logs and metrics (templated by 1-shot `choreo-opensearch-init`) |
| **9** | `choreo-fluent-bit` | `fluent/fluent-bit:3.2` | `localhost:2020` | WSO2-configured log & metrics shipper tailing `bi_logs_*` and `mi_logs` into OpenSearch |

---

## 3. Existing Enterprise Stack → Integrator 5.1 Non-Invasive Overlay

![Existing Enterprise Systems to Choreo Labs Integrator 5.1 Overlay](images/existing-vs-integrator.gif)

> Interactive HTML drawing source: [`existing-vs-integrator-architecture.html`](existing-vs-integrator-architecture.html)

| Dimension | Existing Enterprise Stack (As-Is) | With Choreo Labs Integrator 5.1 Overlay |
|---|---|---|
| **Core Systems** | Siloed Payments, ERP/XML, Banking, and Insurance platforms | Kept completely untouched — connected once via ESB mediation (`17` routes) |
| **Legacy Protocols** | XML/EDI feeds and point-to-point batch scripts | Real-time Apache Synapse XML-to-JSON transformation (`POST /esb/xml/purchase-order`) |
| **AI Tool Access** | Uncontrolled scripts or hardcoded mock JSON | Governed Streamable HTTP MCP Server (`8` read-only tools) |
| **AI Security & PII** | Raw customer data sent straight to external LLMs | Centralized AI Gateway (`1 ms` shields + PII masking + Reply Guardrail flags) |
| **Write Governance** | Risky unsupervised mutations or manual swivel-chair ops | Durable HITL approval gates (**Supervisor**, **Planner**, **Loan Officer**, **Advisor**) + PostgreSQL receipts |
| **Fleet Observability** | Disconnected logs across legacy and AI services | Unified **WSO2 ICP 2.1.0 + OpenSearch** showing MI ESB + BI MCP + BI AI Agents in one console |

---

## 4. WSO2 ICP 2.1.0 + OpenSearch Observability Pipeline

You view **both Metrics and Logs directly inside ICP (`https://localhost:9446`)** — OpenSearch acts purely as the queryable storage backend behind ICP's `/icp/observability/*` adapter:

| Runtime | Log / Metric Emitter | OpenSearch Indices | What Shows Inside ICP (`https://localhost:9446`) |
|---|---|---|---|
| `ai-agent` (BI) | `ballerina/log` + `ballerinax/metrics.logs:1.2.1` | `ballerina-application-logs-*`, `ballerina-metrics-logs-*` | Live **Metrics** (inbound/outbound throughput, latency percentiles, error rate) + searchable **Logs** |
| `mcp-server` (BI) | `ballerina/log` + `ballerinax/metrics.logs:1.2.1` | `ballerina-application-logs-*`, `ballerina-metrics-logs-*` | Live **Metrics** for `/mcp` calls + searchable **Logs** |
| `esb-gateway` (MI 4.7.0) | `wso2carbon.log` (ISO-8601 + `[icp.runtimeId=...]`) + `[mediation] flow.statistics` (`SYNAPSE_ANALYTICS_DATA`) | `mi-application-logs-*`, `mi-metrics-logs-*` | Live **API Metrics** (`/esb/v1`, `/esb/xml`), auto-discovered Synapse REST APIs, and searchable **Logs** |

| Live Runtime Metrics Inside ICP (`https://localhost:9446`) | Live Searchable Logs Inside ICP (`https://localhost:9446`) |
|---|---|
| ![WSO2 ICP Live Metrics](images/icp-metrics.png) | ![WSO2 ICP Live Logs](images/icp-logs.png) |

---

## 5. Integration Inventory

### 8 Streamable HTTP MCP Tools (`mcp_server/` on `:9091/mcp`)

| Tool Name | Underlying ESB Route | Purpose |
|---|---|---|
| `searchCustomers` | `GET /esb/v1/customers/search` | Search 800 seeded customer profiles by name, ID, city, or segment |
| `getPaymentWalletAndTransactions` | `GET /esb/v1/payments/customers/{id}` | Retrieve wallet status, balance, and recent transactions |
| `getFlaggedPaymentsQueue` | `GET /esb/v1/payments/flagged` | List open `PENDING_SETTLEMENT`, `DUPLICATE_SUSPECTED`, and `CLEARING_TIMEOUT` items |
| `getErpInventoryAlerts` | `GET /esb/v1/erp/inventory/alerts` | Fetch `CRITICAL` and `LOW_STOCK` SKUs across global hubs |
| `getErpPurchaseOrders` | `GET /esb/v1/erp/orders` | Inspect ERP purchase orders filtered by status |
| `getBankingAndLoanProfile` | `GET /esb/v1/banking/customers/{id}` | Retrieve credit score, DSR%, cash inflows, consent flag, and pending loans |
| `getInsurancePolicies` | `GET /esb/v1/insurance/customers/{id}` | Retrieve active/lapsed policies, coverage limits, and open claims |
| `getRetailLoyaltyProfile` | `GET /esb/v1/retail/customers/{id}` | Retrieve loyalty tier, monthly spend, basket size, and store alerts |

### 17 ESB Mediation Endpoints (`esb_gateway/` on `:8290`)

- **16 REST routes** under `/esb/v1/*` (`EnterpriseEsbGatewayAPI.xml`): health probe, database stats, customer search/summary, payments profile/flagged queue/refund escalation, ERP inventory alerts/orders/PO creation/reconciliation, banking profile/loan pre-approval, insurance profile/offer issuance, and retail loyalty profile.
- **1 Legacy XML-to-JSON bridge** at `POST /esb/xml/purchase-order` (`LegacyErpXmlBridgeAPI.xml`) returning `X-ESB-Engine: Choreo-Labs-ESB-MI-4.7.0` and `X-ESB-Transform: XML-to-JSON-Synapse`.

### 5,600 Auto-Seeded PostgreSQL Records (`core_backend/` on `:5439`)

| Table | Seeded Rows | Flagship Anchor Records (`CUST-1001`..`CUST-1008`) |
|---|---:|---|
| `customers` | 800 | Elena Vance, Marcus Chen, Priya Nair, Kenji Tanaka (high-DSR `49.8%`), Sofia Morales (opt-out consent), David Okafor (lapsed policy), Amara Patel (open claim), Oliver Laurent (Zurich wire) |
| `payment_wallets` | 800 | Linked 1:1 with customers |
| `payment_transactions` | 2,000 | `TX-88412` (`$12,500` stuck), `TX-88905` (duplicate), `TX-88950` (clearing timeout), `TX-88961` (stuck), `TX-88972` (duplicate wire), `TX-88985` (ready to reconcile) |
| `erp_products` | 100 | `SKU-FLR-25`, `SKU-FLR-50`, `SKU-COF-30`, `SKU-NDL-24`, `SKU-TEA-24`, `SKU-VIT-10` |
| `erp_inventory` | 400 | `INV-0001`..`INV-0006` (`LOW_STOCK` & `CRITICAL` alerts across Singapore, London, Austin, Tokyo, Toronto, Zurich) |
| `erp_purchase_orders` | 600 | `PO-2026-1001`..`PO-2026-1004` (`PENDING_PAYMENT` & `OPEN` for live reconciliation) |
| `loan_applications` | 400 | `LN-2026-441` (DSR `27.5%` pass), `LN-2026-442` (DSR `49.8%` decline), `LN-2026-443` (DSR `20.88%` fast-track) |
| `insurance_policies` | 500 | Active collateral (`POL-KM-3309`), lapsed policy (`POL-LAP-4401`), open claim (`POL-CLM-5502`), coverage gap (`CUST-1003`) |
| `action_receipts` & `governance_events` | Live | Persists every approved HITL receipt, prompt guardrail block, and reply guardrail flag |
