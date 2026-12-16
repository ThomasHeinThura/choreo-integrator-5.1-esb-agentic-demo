# Choreo Labs Integrator 5.1 — All-in-One ESB, MCP, ICP & Agentic AI Demo

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ThomasHeinThura/choreo-integrator-5.1-esb-agentic-demo?label=GHCR%20Release)](https://github.com/ThomasHeinThura/choreo-integrator-5.1-esb-agentic-demo/releases)
[![Multi-Arch](https://img.shields.io/badge/Docker-amd64%20%7C%20arm64-2496ED)](docker-compose.ghcr.yml)

A self-contained, vendor-neutral **9-container Docker showcase** proving how **Choreo Labs Integrator 5.1** (Ballerina `2201.14.2` on `ballerina/jvm-runtime:4.0`) layers **Apache Synapse ESB 4.7.0 mediation**, a **Streamable HTTP MCP server**, **AI Gateway Prompt + Reply guardrails**, **Human-in-the-Loop (HITL) durable approvals**, and **WSO2 Integration Control Plane (ICP 2.1.0) with live OpenSearch Metrics & Logs** on top of a live **5,600-record PostgreSQL 18** enterprise backend — with **zero local compilation required**.

> *"Most AI demos wrap an LLM around fake JSON. Here we run the real enterprise stack: 5,600 live records in PostgreSQL across Payments, ERP, Lending, and Insurance; an Apache Synapse ESB with 17 routes; an MCP server exposing 8 read-only tools; 4 governed AI agents on Choreo Labs Integrator 5.1; and WSO2 ICP 2.1.0 streaming live Metrics and Logs from OpenSearch. Every prompt and reply passes through an AI Gateway first, and no agent can write to the database without a human clicking Approve."*

---

## Quick Start (Pull Prebuilt Images First — Zero Local Build)

All 5 custom services are published as multi-arch (**`linux/amd64` + `linux/arm64`**) images on **GitHub Container Registry (`ghcr.io`)** under `:latest` and tagged releases (`:v1.1.1`), running natively on Apple Silicon Macs and Linux/x86 servers.

> [!IMPORTANT]
> **REQUIRED BEFORE TESTING AI AGENTS — Bring Your Own AI Model (`.env`)**
>
> Your LLM credentials (`MODEL_SERVICE_URL`, `MODEL_API_KEY`, `MODEL_DEPLOYMENT_ID`) are the **only external requirement**. **Without an AI model configured in `.env`, the 4 live AI Agents cannot answer chat prompts or run HITL workflows.**
>
> **Supported out of the box:** **LiteLLM Gateway** (Bearer auth + automatic `x-litellm-trace-id`), **Azure AI Foundry / Azure OpenAI**, **OpenRouter**, **OpenAI API**, **Groq / Together**, and **Local Ollama**.
> *(Even without a key, the Web UI, ICP 2.1.0, OpenSearch Metrics & Logs, ESB XML-to-JSON bridge, 8 MCP tools, 5,600-row PostgreSQL database, and 0-LLM Prompt Injection blocks all work.)*

### 1. Clone & Configure `.env`

```bash
git clone https://github.com/ThomasHeinThura/choreo-integrator-5.1-esb-agentic-demo.git
cd choreo-integrator-5.1-esb-agentic-demo
cp .env.example .env
```

Edit `.env` with your AI provider (see **[Setup & AI Model Recipes](docs/SETUP-AND-MODELS.md)** for LiteLLM, Azure, OpenRouter, OpenAI, Groq, and Ollama examples):

```env
# Example: LiteLLM / OpenRouter / OpenAI (auto-detected) or Azure Foundry
MODEL_PROVIDER=auto
MODEL_SERVICE_URL=https://<your-gateway-or-azure-endpoint>/v1
MODEL_API_KEY=<your-api-key>
MODEL_DEPLOYMENT_ID=<your-model-name>
POSTGRES_PASSWORD=choreo_demo_pass
```

### 2. Pull Prebuilt Images, Start All 9 Containers & Auto-Connect ICP + OpenSearch

```bash
./run.sh
```

Or run the equivalent steps manually:

```bash
docker compose pull             # Pull prebuilt multi-arch GHCR + official images
docker compose up -d --wait     # Boot all 9 containers, auto-seed 5,600 rows & init OpenSearch
./scripts/connect-icp.sh        # Connect ESB (MI), MCP (BI) & AI Agent (BI) to ICP 2.1.0
```

### 3. Open Your Live Consoles

| Console | URL | Login / Notes |
|---|---|---|
| **Interactive Showcase Console (Web UI)** | [http://localhost:3000](http://localhost:3000) | React 19 + Nginx Docker UI; check the 4 green dots in the top health ribbon |
| **WSO2 Integration Control Plane (ICP 2.1.0)** | [https://localhost:9446](https://localhost:9446) | **`admin` / `admin`** → **Enterprise Showcase → `dev`** (live **Runtimes**, **Metrics** & **Logs** via OpenSearch!) |
| **ESB Gateway Health (`MI 4.7.0`)** | [http://localhost:8290/esb/v1/health](http://localhost:8290/esb/v1/health) | 16 REST routes + `POST /esb/xml/purchase-order` |
| **Core Backend Swagger (`5,600` rows)** | [http://localhost:8080/docs](http://localhost:8080/docs) | Live FastAPI + PostgreSQL 18 OpenAPI explorer |

---

## Documentation Index

| Document | Best For |
|---|---|
| **[Setup & AI Model Guide (`docs/SETUP-AND-MODELS.md`)](docs/SETUP-AND-MODELS.md)** | Copy-paste `.env` recipes for LiteLLM, Azure Foundry, OpenRouter, OpenAI, Groq & Ollama, sharing `.env`, troubleshooting |
| **[Architecture & Observability (`docs/ARCHITECTURE-AND-OBSERVABILITY.md`)](docs/ARCHITECTURE-AND-OBSERVABILITY.md)** | All 9 containers, animated architecture flows, 8 MCP tools, 17 ESB routes, 5,600 PG rows, ICP + OpenSearch pipeline |
| **[Full Presenter Guide (`PRESENTER-GUIDE.md`)](PRESENTER-GUIDE.md)** | Live demo walkthrough, talking points, and pre-demo checklist |
| **[5-Minute Quick Script (`DEMO-SCRIPT.md`)](DEMO-SCRIPT.md)** | Tight 5-minute executive walkthrough |
| **[100 Demo Prompts (`DEMO-PROMPTS-100.md`)](DEMO-PROMPTS-100.md)** | 100 ready-to-paste prompts covering all 4 agents, edge cases, and guardrail flags |
| **[MCP Server (`mcp_server/README.md`)](mcp_server/README.md)** · **[AI Agent (`ai_agent/README.md`)](ai_agent/README.md)** | Integrator 5.1 project-level documentation for IDE & code reviews |

---

## Visual Overview

### End-to-End Architecture & Non-Invasive Overlay

| End-to-End Request & Control Flow | Existing Enterprise Stack → Integrator 5.1 Overlay |
|---|---|
| ![End-to-End Architecture](docs/images/architecture-flow.gif) | ![Existing vs Integrator Overlay](docs/images/existing-vs-integrator.gif) |

### Choreo Labs Integrator 5.1 Designer & Interactive Showcase Console

| Integrator 5.1 AI Agent Canvas | Showcase Console (Dark Theme + Live Animated Flow) |
|---|---|
| ![Integrator 5.1 AI Agent Designer](docs/images/integrator-agent-designer.png) | ![Showcase Console Dark](docs/images/showcase-ui-dark.png) |

### WSO2 Integration Control Plane (ICP 2.1.0 — Live OpenSearch Metrics & Logs)

| Live Runtime Metrics in ICP (OpenSearch) | Live Centralized Logs in ICP (OpenSearch) |
|---|---|
| ![WSO2 ICP Live Metrics](docs/images/icp-metrics.png) | ![WSO2 ICP Live Logs](docs/images/icp-logs.png) |

---

## The 4 Enterprise AI Agents

All 4 domain agents run inside [`ai_agent/agents.bal`](ai_agent/agents.bal) behind the same AI Gateway guardrails, policy RAG tool (`searchEnterprisePolicies`), and 8-tool MCP catalog:

| # | Agent | Domain Focus | HITL Write Gate (`requiresApproval: true`) |
|---|---|---|---|
| **1** | **Payments Recovery** (`payments`) | Open flagged queue, stuck wires (`TX-88412`), duplicate charges, refund SOPs | `escalatePaymentRefund` → **Supervisor** approval |
| **2** | **ERP Supply Chain** (`erp`) | Low-stock / critical alerts (`SKU-FLR-25`), PO creation, payment-to-PO reconciliation | `createErpPurchaseOrder`, `reconcilePaymentWithErp` → **Planner / Finance** approval |
| **3** | **SME Credit & Lending** (`lending`) | Parallel banking + payment turnover + collateral check (`DSR <= 40%`, `CUST-1004` `49.8%` decline edge case) | `submitLoanPreApproval` → **Loan Officer** approval |
| **4** | **Customer 360 Offer** (`customer360`) | Consent-first (`CUST-1005` opt-out edge case) 4-domain parallel view & coverage-gap offer | `issueCustomerOffer` → **Advisor** approval |

---

## What Each Showcase Proves Live

1. **Autonomous Payment Recovery (HITL):** Reads stuck `$12,500` wire `TX-88412` via MCP → ESB → PostgreSQL, cites `PAYMENT-REFUND-SOP-2026`, pauses for Supervisor approval, and commits a real `RFND-*` ticket.
2. **ERP Stockout → Governed PO Creation:** Detects `CRITICAL`/`LOW_STOCK` inventory, drafts a replenishment PO, pauses for Planner sign-off, and writes a real `PO-2026-*` row via ESB.
3. **Zero-Token AI Gateway Security:** Blocks prompt injection, cyber-abuse, and off-topic/BTC requests in `~1 ms` (`0` LLM calls) and redacts PII (cards, tax IDs, emails, intl/local phones) before calling the LLM.
4. **Legacy XML-to-JSON ESB Bridge:** Transforms raw `<PurchaseOrder>` XML to JSON in flight via Apache Synapse (`POST /esb/xml/purchase-order`) and persists a live ERP order.
5. **Parallel Multi-Domain Reads & Typed `model->generate()`:** Calls 4 enterprise domains in parallel and extracts compile-time typed `FeedbackAnalysis` records with zero manual JSON parsing.
6. **Unified Fleet Management & Live Observability in ICP 2.1.0:** Inspects live MI 4.7.0 APIs, BI MCP/Agent services, **Metrics**, and **Logs** inside `https://localhost:9446` powered by OpenSearch + Fluent Bit.

---

## Developer Commands

```bash
./run.sh --build                  # Build all 5 custom images locally from source
./stop.sh                         # Stop all 9 containers (keeps PostgreSQL, ICP & OpenSearch data)
docker compose down -v && ./run.sh # Wipe volumes and re-seed a clean 5,600-row demo baseline
```

---

## License

Released under the **[MIT License](LICENSE)**.
