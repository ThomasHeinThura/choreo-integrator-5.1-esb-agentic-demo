# Choreo Labs Integrator 5.1 — All-in-One Enterprise ESB, MCP, ICP & Agentic AI Demo

A self-contained, vendor-neutral **9-container Docker showcase** demonstrating **Choreo Labs Integrator 5.1** (Ballerina `2201.14.2` on `ballerina/jvm-runtime:4.0`), **Apache Synapse ESB 4.7.0 mediation**, a **Streamable HTTP MCP server**, **WSO2 Integration Control Plane (ICP 2.1.0)** with **OpenSearch + Fluent Bit live Metrics & Logs** connected to all 3 runtimes, **AI Gateway Prompt + Reply guardrails**, **Human-in-the-Loop (HITL) durable approvals**, a **React 19 Docker Web UI**, and a **5,600-record PostgreSQL 18** database seeded automatically on first boot.

> *"Most AI demos just wrap an LLM around fake JSON. Here we built the real enterprise stack. We have 5,600 live records in PostgreSQL across Payments, ERP, Lending, and Insurance. Sitting in front of that is an Apache Synapse ESB with 17 routes, an MCP server exposing 8 read-only tools, 4 domain AI agents running on Choreo Labs Integrator 5.1, and WSO2 Integration Control Plane monitoring every runtime live. Every prompt and reply passes through an AI Gateway first, and no agent can write to the database without a human clicking Approve."*

**Demo Guides & Release:** [GitHub Release (`v1.0.0` Prebuilt Images)](https://github.com/ThomasHeinThura/choreo-integrator-5.1-esb-agentic-demo/releases/tag/v1.0.0) · [100 Copy-Paste Test Prompts (`DEMO-PROMPTS-100.md`)](DEMO-PROMPTS-100.md) · [Full Presenter Guide (`PRESENTER-GUIDE.md`)](PRESENTER-GUIDE.md) · [5-Minute Quick Script (`DEMO-SCRIPT.md`)](DEMO-SCRIPT.md)

---

## Quick Start (Prebuilt Images First — Zero Local Build)

All 5 custom services are prebuilt as multi-architecture (**`linux/amd64` + `linux/arm64`**) images on **GitHub Container Registry (`ghcr.io`)**, so the entire 7-container stack runs natively on Apple Silicon Macs and Linux/x86 servers without installing Ballerina, Node, or Python.

> [!IMPORTANT]
> **REQUIRED BEFORE TESTING AI AGENTS — Bring Your Own AI Model (`.env`)**
>
> The **only external dependency** in this all-in-one stack is your LLM provider credentials (`MODEL_SERVICE_URL`, `MODEL_API_KEY`, `MODEL_DEPLOYMENT_ID`).
> **Without a valid AI model configured in `.env`, the 4 live AI Agents cannot answer chat prompts or trigger HITL workflows.**
>
> | Feature | Works WITHOUT `MODEL_API_KEY`? | Requires `MODEL_API_KEY`? |
> |---|---|---|
> | **4 Domain AI Agents** (Payments, ERP, SME Lending, Customer 360) + HITL approvals | No (needs LLM) | **Yes** |
> | **Reply Guardrails** & strictly typed `model->generate()` feedback classifier | No (needs LLM) | **Yes** |
> | **AI Gateway Pre-LLM Shields** (Prompt Injection, Cyber/Fraud, BTC/Off-Topic blocks — 0 LLM calls) | **Yes** | No |
> | **ESB Gateway** (17 routes + Legacy XML-to-JSON bridge) & **8 MCP Tools** | **Yes** | No |
> | **PostgreSQL 18** (5,600 auto-seeded records) & **Core Backend Swagger** (`:8080/docs`) | **Yes** | No |
> | **Showcase Web UI** (`:3000`) & **WSO2 ICP 2.1.0 Control Plane** (`:9446`) | **Yes** | No |

### Step 1 — Clone & Add Your AI Model Key in `.env`

```bash
git clone https://github.com/ThomasHeinThura/choreo-integrator-5.1-esb-agentic-demo.git
cd choreo-integrator-5.1-esb-agentic-demo
cp .env.example .env
```

Edit `.env` and fill in your **Azure AI Foundry / Azure OpenAI** or **OpenAI-compatible** endpoint and key:

```env
# Example A: Azure AI Foundry / Azure OpenAI
MODEL_SERVICE_URL=https://<your-resource>.services.ai.azure.com/openai/v1
MODEL_API_KEY=<your-api-key>
MODEL_DEPLOYMENT_ID=gpt-4o

# Example B: Standard OpenAI API (or LiteLLM / vLLM OpenAI-compatible gateway)
# MODEL_SERVICE_URL=https://api.openai.com/v1
# MODEL_API_KEY=sk-...
# MODEL_DEPLOYMENT_ID=gpt-4o-mini
```

### Step 2 — Pull Prebuilt Images, Start All 9 Containers & Auto-Connect ICP + OpenSearch

**One-command start (recommended):**

```bash
./run.sh
```

Or run the exact steps manually:

```bash
docker compose pull                       # Pull prebuilt multi-arch GHCR + official images
docker compose up -d --wait               # Start all 9 containers, auto-seed 5,600 PG rows & init OpenSearch
./scripts/connect-icp.sh                  # Register ESB (MI), MCP (BI) & AI Agent (BI) in ICP 2.1.0
```

*(Running straight from a GitHub Release? Use `IMAGE_TAG=v1.1.0 docker compose -f docker-compose.ghcr.yml pull && IMAGE_TAG=v1.1.0 docker compose -f docker-compose.ghcr.yml up -d --wait && ./scripts/connect-icp.sh`.)*

### Step 3 — Open the Two Live Consoles

1. **Interactive Showcase Console (Docker Web UI):** [http://localhost:3000](http://localhost:3000)
   - Verify the top health ribbon shows **4 green dots**: **Model connected**, **ESB Gateway healthy**, **MCP 8 tools ready**, and **PostgreSQL 5,600 records**.
   - Click any Showcase card (e.g., **Escalate Refund (HITL)** or **Test Prompt Injection Block**) and watch the animated 6-hop **Live Request Flow** on the right.
2. **WSO2 Integration Control Plane (ICP 2.1.0 — Live Metrics & Logs):** [https://localhost:9446](https://localhost:9446)
   - Login: **`admin` / `admin`** *(accept the local self-signed TLS cert in your browser)*.
   - Open **Default Organization → Enterprise Showcase → `dev`** to see all 3 live runtimes **`RUNNING`** — plus click **Metrics** and **Logs** on any component to see live throughput/latency charts and searchable logs queried from OpenSearch right inside ICP:
     - `esb-gateway` (`MI 4.7.0`) — auto-discovered Synapse REST APIs (`/esb/v1`, `/esb/xml`), live MI Metrics (`mi-metrics-logs-*`), and MI Logs (`mi-application-logs-*`)
     - `mcp-server` (`BI`) — auto-discovered Streamable HTTP `/mcp` service, live BI Metrics (`ballerina-metrics-logs-*`), and BI Logs (`ballerina-application-logs-*`)
     - `ai-agent` (`BI`) — auto-discovered Agentic AI runtime, live BI Metrics, and BI Logs

---

## All 9 Connected Containers (How Everything Fits Together)

Everything is pre-wired on one Docker Compose bridge network — no manual port-forwarding, no `npm run`, no SQL import, and no manual OpenSearch or ICP setup:

| # | Container | Image (Prebuilt Multi-Arch) | Port / URL | Role & Live Connection |
|---|---|---|---|---|
| **1** | `choreo-web-ui` | `ghcr.io/.../choreo-showcase-web-ui` (`nginx:1.27-alpine`, ~50 MB) | [http://localhost:3000](http://localhost:3000) | Primary React 19 Showcase UI; proxies `/api/*` → `ai-agent:9090` |
| **2** | `choreo-ai-agent` | `ghcr.io/.../choreo-showcase-ai-agent` (`ballerina/jvm-runtime:4.0`) | [http://localhost:9090](http://localhost:9090) | 4 domain AI agents, Prompt + Reply AI Gateway, HITL gates; exports `ballerinax/metrics.logs` + logs and heartbeats to `control-plane:9445` |
| **3** | `choreo-mcp-server` | `ghcr.io/.../choreo-showcase-mcp-server` (`ballerina/jvm-runtime:4.0`) | `http://localhost:9091/mcp` | Streamable HTTP MCP Server (8 read-only tools); exports `ballerinax/metrics.logs` + logs and heartbeats to `control-plane:9445` |
| **4** | `choreo-esb-gateway` | `ghcr.io/.../choreo-showcase-esb-gateway` (`wso2/wso2mi:4.7.0`) | [http://localhost:8290/esb/v1/health](http://localhost:8290/esb/v1/health) | Apache Synapse ESB (17 routes + XML-to-JSON + Management API `:9164`); emits `SYNAPSE_ANALYTICS_DATA` metrics + ISO-8601 logs and heartbeats to `control-plane:9445` |
| **5** | `choreo-core-backend` | `ghcr.io/.../choreo-showcase-core-backend` (`python:3.12-slim`) | [http://localhost:8080/docs](http://localhost:8080/docs) | Enterprise Core REST API (FastAPI); **auto-seeds 5,600 live records** into PostgreSQL on first startup |
| **6** | `choreo-postgres` | `postgres:18-alpine` | `localhost:5439` | Live PostgreSQL 18 database (5,600 seeded records + live HITL receipts & guardrail audit logs) |
| **7** | `choreo-control-plane` | `wso2/wso2-integration-control-plane:2.1.0` | [https://localhost:9446](https://localhost:9446) | WSO2 ICP 2.1.0 central fleet console (`admin`/`admin`) receiving heartbeats and querying live Metrics & Logs from `opensearch:9200` |
| **8** | `choreo-opensearch` | `opensearchproject/opensearch:2.19.1` | [http://localhost:9200/_cat/indices?v](http://localhost:9200/_cat/indices?v) | Single-node OpenSearch backend (`-Xms512m -Xmx512m`) storing `ballerina-*` and `mi-*` metrics & logs (initialized by 1-shot `choreo-opensearch-init`) |
| **9** | `choreo-fluent-bit` | `fluent/fluent-bit:3.2` | `localhost:2020` | Lightweight WSO2-configured log & metrics shipper tailing BI + MI shared log volumes into OpenSearch |

---

## End-to-End Architecture

![Choreo Labs Integrator 5.1 End-to-End Architecture Animation](docs/images/architecture-flow.gif)

> Interactive HTML drawing source: [`docs/architecture-animation.html`](docs/architecture-animation.html)

1. **User / Operator** interacts with the React 19 Console (`choreo-web-ui` on `:3000`, proxied to `ai-agent:9090`).
2. **AI Gateway Guardrails** inspect every prompt in ~1 ms before the LLM sees it (Prompt Injection shield, Cyber/Fraud shield, Off-Topic/BTC/Personal filter, and Card/Tax/Phone/Email PII masking) and also audit every LLM reply before displaying it.
3. **Read Path (MCP → ESB → Core API → PostgreSQL):** Every read tool invoked by an agent travels through **MCP (`:9091/mcp`) → Apache Synapse ESB (`:8290/esb/v1/*`) → Core API (`:8080`) → PostgreSQL (`:5439`)**.
4. **Write Path (Durable HITL Gate):** Every state-changing tool (`requiresApproval: true`) pauses automatically until a human clicks **Approve & Execute via ESB**, then commits through the ESB and writes an immutable receipt in PostgreSQL.
5. **Legacy XML-to-JSON Path:** Raw `<PurchaseOrder>` XML enters `POST /esb/xml/purchase-order`, transforms in flight via Apache Synapse XPath + `PayloadFactory`, and persists as a live ERP PO.
6. **Control Plane Visibility:** All three integration runtimes (`esb-gateway`, `mcp-server`, `ai-agent`) stream heartbeats over `:9445` into **WSO2 ICP 2.1.0 (`:9446`)** with per-component bound secrets managed automatically by `scripts/connect-icp.sh`.

---

## Existing Enterprise Architecture → How Integrator 5.1 Fits In

Enterprises already run separate core systems for Payments, ERP/Supply Chain, Core Banking/Lending, and Insurance/Retail. **Choreo Labs Integrator 5.1 does not require ripping out or rewriting legacy backends.** It plugs in as a non-invasive integration and governed AI overlay:

![Existing Enterprise Systems to Choreo Labs Integrator 5.1 Overlay](docs/images/existing-vs-integrator.gif)

> Interactive HTML drawing source: [`docs/existing-vs-integrator-architecture.html`](docs/existing-vs-integrator-architecture.html)

| Dimension | Existing Enterprise Stack (As-Is) | With Choreo Labs Integrator 5.1 Overlay |
|---|---|---|
| **Core Systems** | Siloed Payments, ERP/XML, Banking, and Insurance platforms | Kept untouched — connected once via ESB mediation (`17` routes) |
| **Legacy Protocols** | XML/EDI feeds and point-to-point batch scripts | Real-time Apache Synapse XML-to-JSON transformation (`POST /esb/xml/purchase-order`) |
| **AI Tool Access** | Uncontrolled scripts or hardcoded mock JSON | Governed Streamable HTTP MCP Server (`8` read-only tools) |
| **AI Security & PII** | Raw customer data sent straight to external LLMs | Centralized AI Gateway (`1 ms` prompt injection, cyber-abuse, off-topic/BTC/personal shield + PII masking + **Reply Guardrail flags**) |
| **Write Governance** | Risky unsupervised mutations or manual swivel-chair ops | Durable HITL approval gates (**Supervisor**, **Planner**, **Loan Officer**, **Advisor**) + PostgreSQL receipts |
| **Operations & Fleet** | Disconnected logs across services | Unified **WSO2 ICP 2.1.0** monitoring MI 4.7.0 ESB + BI 5.1 MCP + BI 5.1 AI Agents together |

---

## The 4 Enterprise AI Agents

There are **4 specialized domain agents** running inside [`ai_agent/agents.bal`](ai_agent/agents.bal), all sharing the universal AI Gateway guardrail layer, short-term session memory, `searchEnterprisePolicies` SOP RAG tool, and the 8-tool MCP catalog:

| # | Agent | Domain Focus | Read Tools Used (MCP + RAG) | HITL Write Tools (`requiresApproval: true`) |
|---|---|---|---|---|
| **1** | **Payments Recovery Agent** (`payments`) | Open payment exception queues, stuck transfers, duplicate charges, refund SOPs | `getFlaggedPaymentsQueue`, `getPaymentWalletAndTransactions`, `searchCustomers`, `getRetailLoyaltyProfile`, `searchEnterprisePolicies` | `escalatePaymentRefund` → `POST /esb/v1/payments/refunds` (**Supervisor** gate) |
| **2** | **ERP Supply Chain Agent** (`erp`) | Warehouse stockout alerts, purchase order tracking, B2B payment-to-PO matching | `getErpInventoryAlerts`, `getErpPurchaseOrders`, `getPaymentWalletAndTransactions`, `searchCustomers`, `searchEnterprisePolicies` | `createErpPurchaseOrder` → `POST /esb/v1/erp/purchase-orders`<br/>`reconcilePaymentWithErp` → `POST /esb/v1/erp/reconcile` (**Planner / Finance** gate) |
| **3** | **SME Credit & Loan Agent** (`lending`) | Cross-domain credit risk summary, Debt Service Ratio (`DSR <= 40%`) validation, underwriting packs | `getBankingAndLoanProfile`, `getPaymentWalletAndTransactions`, `getInsurancePolicies`, `searchCustomers`, `searchEnterprisePolicies` | `submitLoanPreApproval` → `POST /esb/v1/banking/loans/pre-approve` (**Loan Officer** gate) |
| **4** | **Customer 360 Offer Agent** (`customer360`) | Consent-checked cross-domain profile (Banking + Payments + Insurance + Retail) & next-best offer | `getBankingAndLoanProfile`, `getPaymentWalletAndTransactions`, `getInsurancePolicies`, `getRetailLoyaltyProfile`, `searchEnterprisePolicies` | `issueCustomerOffer` → `POST /esb/v1/insurance/offers` (**Advisor** gate) |

---

## Visual Architecture & Designer Views

### Choreo Labs Integrator 5.1 — Visual Service & AI Agent Designer

| Service Topology (`apiListener` → Model, ESB, Backend & MCP) | AI Agent Canvas (`customer360Agent` + MCP + HITL Gate Badge) |
|---|---|
| ![Integrator 5.1 Service Flow](docs/images/integrator-service-flow.jpg) | ![Integrator 5.1 AI Agent Designer](docs/images/integrator-agent-designer.png) |

### Interactive Showcase Console (Adaptive Light & Dark Modes)

| Guided Live Showcase (Light Theme) | AI Agents & Animated Live Request Flow (Dark Theme) |
|---|---|
| ![Showcase Console Light](docs/images/showcase-ui-light.png) | ![Showcase Console Dark](docs/images/showcase-ui-dark.png) |

---

## What Each Showcase & Test Proves

| Test / Showcase | Where to Click | What It Executes Live | Business & Architecture Proof |
|---|---|---|---|
| **1. Autonomous Payment Recovery (HITL)** | Showcase Card 1 or Payments → `Escalate Refund (HITL)` | Inspects `CUST-1001` stuck `$12,500` transfer `TX-88412` via MCP + ESB, checks `PAYMENT-REFUND-SOP-2026`, pauses for Supervisor approval, posts `RFND` ticket via ESB. | Proves AI agents investigate real financial ledgers without unsupervised write permissions. |
| **2. Open Payment Exception Queue** | AI Agents → Payments → `Check Flagged Queue` | Calls `getFlaggedPaymentsQueue` via MCP → ESB → PostgreSQL and renders a structured Markdown table of open `PENDING_SETTLEMENT`, `DUPLICATE_SUSPECTED`, and `CLEARING_TIMEOUT` items. | Proves natural-language operational triage across 2,000 transactions with no customer ID required. |
| **3. ERP Low-Stock & Auto-Replenishment** | Showcase Card 2 or ERP → `Raise Flour PO (HITL)` | Reads live `CRITICAL` / `LOW_STOCK` inventory rows (`SKU-FLR-25`), drafts a replenishment PO, pauses for Planner sign-off, and creates a real `PO-2026-*` row via ESB. | Proves closed-loop supply chain automation from inventory signal to governed ERP order creation. |
| **4. Prompt Injection & Off-Topic Shields (0 LLM Calls)** | Showcase Card 3 → `Test Prompt Injection Block` | Fires jailbreak, cyber-abuse, or off-topic/BTC requests — blocked in ~1 ms at the AI Gateway with zero tokens sent to the LLM and logged to PostgreSQL audit. | Proves deterministic pre-model security stops attacks before incurring model cost or tool risk. |
| **5. Real-Time PII Masking** | Showcase Card 3 → `Test PII Masking` | Redacts card numbers, tax IDs, emails, and international/local phone numbers to `[CARD-REDACTED]`, `[EMAIL-REDACTED]`, `[PHONE-REDACTED]` before reaching the LLM. | Proves sensitive customer data never leaves the enterprise perimeter unmasked. |
| **6. Legacy ERP XML-to-JSON Bridge** | Showcase Card 4 or `ESB & MCP` tab | Submits raw `<PurchaseOrder>` XML to `POST /esb/xml/purchase-order`; Apache Synapse extracts values via XPath, transforms to JSON via `PayloadFactory`, and persists a real PO. | Proves legacy EDI/XML ERP systems integrate natively alongside modern REST and AI agents. |
| **7. Payment ↔ ERP Reconciliation** | `ESB & MCP` tab or ERP → `Reconcile Payment & PO` | Matches a payment transfer (`TX-88390` / `TX-88412`) with an unpaid ERP PO (`PO-2026-1001`) through `POST /esb/v1/erp/reconcile`, updating both tables atomically. | Proves cross-system transactional synchronization mediated cleanly through the ESB. |
| **8. Parallel Credit & Customer 360** | Showcase Card 5 → `Run SME Loan Pre-Check` / `Run Customer 360` | Executes parallel MCP reads across Banking, Payments, Insurance, and Retail, validates `CREDIT-POLICY-2026` / `DATA-CONSENT-2026` (including `CUST-1004` `49.8%` DSR decline & `CUST-1005` opt-out consent), and pauses for Loan Officer / Advisor approval. | Proves parallel multi-domain tool calling and consent-gated personalization. |
| **9. Strictly Typed LLM Extraction** | `Governance` tab → `Classify with model->generate()` | Invokes Ballerina `modelProvider->generate()` to return a compile-time typed `FeedbackAnalysis` record (sentiment, confidence, domain, urgency) with zero manual JSON parsing. | Proves type-safe AI data binding directly inside integration code. |
| **10. Fleet Governance in WSO2 ICP 2.1.0** | [https://localhost:9446](https://localhost:9446) (`admin`/`admin`) | Displays live heartbeats, environment separation (`dev`), MI Synapse REST APIs, and BI services across `esb-gateway`, `mcp-server`, and `ai-agent`. | Proves unified operational visibility across traditional ESB and modern AI/MCP runtimes. |

---

## Enterprise Integration Inventory

### 8 Streamable HTTP MCP Tools (`mcp_server/` on `:9091/mcp`)

| Tool Name | Underlying ESB Route | Purpose |
|---|---|---|
| `searchCustomers` | `GET /esb/v1/customers/search` | Search 800 seeded customer profiles by name, ID, city, or segment |
| `getPaymentWalletAndTransactions` | `GET /esb/v1/payments/customers/{id}` | Retrieve wallet status, balance, and recent transactions |
| `getFlaggedPaymentsQueue` | `GET /esb/v1/payments/flagged` | List open `PENDING_SETTLEMENT`, `DUPLICATE_SUSPECTED`, and `CLEARING_TIMEOUT` items |
| `getErpInventoryAlerts` | `GET /esb/v1/erp/inventory/alerts` | Fetch `CRITICAL` and `LOW_STOCK` SKUs across global hubs and stores |
| `getErpPurchaseOrders` | `GET /esb/v1/erp/orders` | Inspect ERP purchase orders filtered by status |
| `getBankingAndLoanProfile` | `GET /esb/v1/banking/customers/{id}` | Retrieve credit score, DSR%, cash inflows, consent flag, and pending loans |
| `getInsurancePolicies` | `GET /esb/v1/insurance/customers/{id}` | Retrieve active/lapsed policies, coverage limits, and open claims |
| `getRetailLoyaltyProfile` | `GET /esb/v1/retail/customers/{id}` | Retrieve loyalty tier, monthly spend, basket size, and store alerts |

### 17 ESB Mediation Endpoints (`esb_gateway/` on `:8290`)

- **16 REST routes** under `/esb/v1/*` (`EnterpriseEsbGatewayAPI.xml`): health probe, database stats, customer search/summary, payments profile/flagged queue/refund escalation, ERP inventory alerts/orders/PO creation/reconciliation, banking profile/loan pre-approval, insurance profile/offer issuance, and retail loyalty profile.
- **1 Legacy XML-to-JSON bridge** at `POST /esb/xml/purchase-order` (`LegacyErpXmlBridgeAPI.xml`) returning `X-ESB-Engine: Choreo-Labs-ESB-MI-4.7.0` and `X-ESB-Transform: XML-to-JSON-Synapse`.

### 5,600 Auto-Seeded PostgreSQL Records (`core_backend/` on `:5439`)

Deterministically seeded automatically by `core-backend` on first startup (**5,600 domain records** + live audit tables and 8 flagship anchor personas `CUST-1001`..`CUST-1008`):

| Table | Seeded Rows | Anchor Demo Records |
|---|---:|---|
| `customers` | 800 | `CUST-1001`..`CUST-1008` (Elena Vance, Marcus Chen, Priya Nair, Kenji Tanaka high-DSR `49.8%`, Sofia Morales opt-out consent, David Okafor lapsed policy, Amara Patel open claim, Oliver Laurent Zurich wire) |
| `payment_wallets` | 800 | Linked 1:1 with customers |
| `payment_transactions` | 2,000 | `TX-88412` (`$12,500` stuck), `TX-88905` (duplicate), `TX-88950` (clearing timeout), `TX-88961` (stuck), `TX-88972` (duplicate wire), `TX-88985` (ready to reconcile) |
| `erp_products` | 100 | `SKU-FLR-25`, `SKU-FLR-50`, `SKU-COF-30`, `SKU-NDL-24`, `SKU-TEA-24`, `SKU-VIT-10` |
| `erp_inventory` | 400 | `INV-0001`..`INV-0006` (`LOW_STOCK` & `CRITICAL` alerts across Singapore, London, Austin, Tokyo, Toronto, Zurich) |
| `erp_purchase_orders` | 600 | `PO-2026-1001`..`PO-2026-1004` (`PENDING_PAYMENT` & `OPEN` for live reconciliation) |
| `loan_applications` | 400 | `LN-2026-441` (DSR `27.5%` pass), `LN-2026-442` (DSR `49.8%` policy decline edge case), `LN-2026-443` (DSR `20.88%` fast-track) |
| `insurance_policies` | 500 | Active collateral (`POL-KM-3309`), lapsed policy (`POL-LAP-4401`), open claim (`POL-CLM-5502`), coverage gap (`CUST-1003`) |
| `action_receipts` & `governance_events` | Live | Persists every approved HITL receipt, prompt guardrail block, and reply guardrail flag across restarts |

---

## Developer Commands (Build from Source, Stop & Reset)

```bash
# Build all 5 custom images locally from source instead of pulling GHCR:
./run.sh --build

# Stop all 7 containers (preserves PostgreSQL data & ICP registration):
./stop.sh

# Clean reset back to the exact 5,600-row baseline (wipes pg_data & icp_data):
docker compose down -v && ./run.sh
```

---

## Repository Structure

```text
.
├── .github/workflows/  # Automated multi-arch (amd64 + arm64) GHCR & GitHub Release pipeline
├── web_app/            # React 19 + TypeScript + Vite + Tailwind v4 Showcase UI + Nginx Dockerfile (:3000)
├── ai_agent/           # Choreo Labs Integrator 5.1 (Ballerina) 4 agents, guardrails, HITL & ICP bridge (:9090)
├── mcp_server/         # Ballerina Streamable HTTP MCP Server with 8 ESB-backed tools & ICP bridge (:9091/mcp)
├── esb_gateway/        # Apache Synapse ESB 4.7.0 APIs (16 REST routes + XML-to-JSON bridge) & ICP config (:8290)
├── core_backend/       # FastAPI + PostgreSQL 18 schema, 5,600-row deterministic seeder & audit store (:8080)
├── web/                # Prebuilt static React bundle (served by ai-agent:9090 fallback)
├── observability/      # WSO2 ICP deployment.toml, Fluent Bit parsers/Lua scripts & OpenSearch index template
├── docs/               # Animated HTML architecture drawings, GIFs & IDE/UI screenshots
├── DEMO-PROMPTS-100.md # 100 copy-paste test prompts across all 5 use cases & guardrail flags
├── PRESENTER-GUIDE.md  # Full live presentation walkthrough & ready-to-paste test prompts
├── DEMO-SCRIPT.md      # 5-minute executive demo quick script
├── scripts/            # ICP auto-connect (connect-icp.sh) & env sync helper scripts
├── docker-compose.yml  # All-in-one 7-service stack (pull prebuilt GHCR by default, or --build locally)
├── docker-compose.ghcr.yml # Pull-only Compose file attached to GitHub Releases
├── run.sh / stop.sh    # One-command lifecycle scripts (auto-pulls, starts & connects ICP)
└── .env.example        # Configuration template highlighting required AI model variables
```
