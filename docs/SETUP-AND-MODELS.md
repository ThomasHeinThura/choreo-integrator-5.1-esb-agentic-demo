# Setup & AI Model Configuration Guide

A plain-English guide to running the all-in-one **9-container** Choreo Labs Integrator 5.1 showcase with prebuilt multi-arch Docker images (`linux/amd64` + `linux/arm64`) and connecting any LLM provider.

---

## 1. Prerequisites

- **Docker Desktop** (Mac Apple Silicon / Intel / Windows) or **Docker Engine + Compose v2** (Linux), with ~4 GB RAM free for the 9 containers.
- **An AI Model API Key** (LiteLLM, Azure AI Foundry / Azure OpenAI, OpenRouter, OpenAI, Groq, Together, or local Ollama).
- You do **not** need Ballerina, Java, Node.js, or Python installed locally when using prebuilt images.

---

## 2. Why an AI Model Key Is Required

Every database record (`5,600` PostgreSQL rows), ESB route (`17` routes), MCP tool (`8` tools), React Web UI (`:3000`), WSO2 Control Plane (`:9446`), and OpenSearch observability pipeline is self-contained in Docker. **Your LLM endpoint is the only external configuration you supply in `.env`.**

| Capability | Works WITHOUT `MODEL_API_KEY`? | Requires `MODEL_API_KEY`? |
|---|---|---|
| **4 Domain AI Agents** (Payments, ERP, SME Lending, Customer 360) + HITL approvals | No | **Yes** |
| **Reply Guardrails** & typed `model->generate()` feedback classifier | No | **Yes** |
| **Pre-LLM AI Gateway Shields** (Prompt Injection, Cyber/Fraud, BTC/Off-Topic — 0 LLM calls) | **Yes** | No |
| **ESB Gateway** (`17` routes + Legacy XML-to-JSON bridge) & **8 MCP Tools** | **Yes** | No |
| **PostgreSQL 18** (`5,600` auto-seeded records) & **Core Backend Swagger** (`:8080/docs`) | **Yes** | No |
| **Showcase Web UI** (`:3000`), **WSO2 ICP 2.1.0** (`:9446`), **OpenSearch Metrics & Logs** | **Yes** | No |

---

## 3. Copy-Paste `.env` Recipes (All Supported AI Providers)

Copy the template first:

```bash
cp .env.example .env
```

Choose the provider block that matches your endpoint. `MODEL_PROVIDER=auto` detects Azure (`azure.com` URLs) vs OpenAI-compatible gateways automatically, or you can set `MODEL_PROVIDER=azure` / `MODEL_PROVIDER=openai` explicitly.

### Option A — LiteLLM AI Gateway
Supports virtual keys, `Authorization: Bearer` auth, arbitrary model aliases, and **automatically attaches a unique `x-litellm-trace-id` header** on every LLM request (so teams enforcing trace IDs work out of the box):

```env
MODEL_PROVIDER=openai
MODEL_SERVICE_URL=https://<your-litellm-gateway>/v1
MODEL_API_KEY=sk-<your-virtual-key>
MODEL_DEPLOYMENT_ID=<model-alias-from-v1-models>
POSTGRES_PASSWORD=choreo_demo_pass
```

### Option B — Azure AI Foundry / Azure OpenAI (Direct)
Connects directly using Azure's `api-key` header and Chat Completions v1 surface:

```env
MODEL_PROVIDER=azure
MODEL_SERVICE_URL=https://<your-resource>.services.ai.azure.com/openai/v1
MODEL_API_KEY=<your-azure-api-key>
MODEL_DEPLOYMENT_ID=gpt-4o
POSTGRES_PASSWORD=choreo_demo_pass
```

### Option C — OpenRouter (GPT, Claude, Gemini, Qwen, Llama)
Automatically includes `Authorization: Bearer`, `HTTP-Referer`, and `X-Title` headers:

```env
MODEL_PROVIDER=openai
MODEL_SERVICE_URL=https://openrouter.ai/api/v1
MODEL_API_KEY=sk-or-v1-<your-openrouter-key>
MODEL_DEPLOYMENT_ID=openai/gpt-4o-mini
POSTGRES_PASSWORD=choreo_demo_pass
```

### Option D — OpenAI API (Direct)

```env
MODEL_PROVIDER=openai
MODEL_SERVICE_URL=https://api.openai.com/v1
MODEL_API_KEY=sk-<your-openai-key>
MODEL_DEPLOYMENT_ID=gpt-4o-mini
POSTGRES_PASSWORD=choreo_demo_pass
```

### Option E — Groq, Together, Fireworks, or vLLM

```env
MODEL_PROVIDER=openai
MODEL_SERVICE_URL=https://api.groq.com/openai/v1
MODEL_API_KEY=gsk_<your-api-key>
MODEL_DEPLOYMENT_ID=llama-3.3-70b-versatile
POSTGRES_PASSWORD=choreo_demo_pass
```

### Option F — Local Ollama (Zero Cloud Cost)
Pull a tool-calling model on your host machine (`ollama pull qwen2.5:14b`) and point `.env` at `host.docker.internal`:

```env
MODEL_PROVIDER=openai
MODEL_SERVICE_URL=http://host.docker.internal:11434/v1
MODEL_API_KEY=ollama
MODEL_DEPLOYMENT_ID=qwen2.5:14b
POSTGRES_PASSWORD=choreo_demo_pass
```

---

## 4. Starting the All-in-One Stack

### Fastest Way (Prebuilt Multi-Arch Images from GHCR — Recommended)

```bash
./run.sh
```

What `./run.sh` does automatically:
1. Pulls the latest prebuilt multi-arch (`amd64` + `arm64`) images from `ghcr.io` + official Docker Hub images.
2. Starts all **9 containers** (`postgres`, `opensearch`, `opensearch-init`, `control-plane`, `core-backend`, `esb-gateway`, `mcp-server`, `ai-agent`, `fluent-bit`, `web-ui`).
3. Auto-seeds **5,600 live records** into PostgreSQL on first boot.
4. Installs the WSO2 OpenSearch index template so ICP Logs and Metrics query cleanly.
5. Runs `./scripts/connect-icp.sh` to create the **Enterprise Showcase** project + 3 components (`esb-gateway`, `mcp-server`, `ai-agent`) in ICP 2.1.0, stores per-component secrets in `.env` (`chmod 600`), and verifies all 3 report `RUNNING`.

### Manual Commands (Equivalent to `./run.sh`)

```bash
docker compose pull
docker compose up -d --wait
./scripts/connect-icp.sh
```

### Pin a Specific Release Version

```bash
IMAGE_TAG=v1.1.1 docker compose -f docker-compose.ghcr.yml pull
IMAGE_TAG=v1.1.1 docker compose -f docker-compose.ghcr.yml up -d --wait
./scripts/connect-icp.sh
```

### Build Locally from Source (For Developers)

```bash
./run.sh --build
```

---

## 5. Sharing `.env` Safely With Teammates

- **Never commit `.env` to Git** (already excluded in `.gitignore`).
- When sharing `.env` with a colleague for a workshop or demo, share **only** `MODEL_PROVIDER`, `MODEL_SERVICE_URL`, `MODEL_API_KEY`, `MODEL_DEPLOYMENT_ID`, and `POSTGRES_PASSWORD`.
- **Leave `ICP_SECRET_ESB`, `ICP_SECRET_MCP`, and `ICP_SECRET_AGENT` blank** in the shared file — each teammate's local `./run.sh` / `./scripts/connect-icp.sh` generates fresh secrets bound to their own local ICP database automatically.

---

## 6. Everyday Lifecycle & Troubleshooting

| Task | Command |
|---|---|
| Check container health | `docker compose ps` |
| Stop stack (keep DB + ICP state) | `./stop.sh` |
| Reset to clean 5,600-row baseline | `docker compose down -v && ./run.sh` |
| Switch model in `.env` without rebuilding | Edit `.env`, then `docker compose up -d --force-recreate --no-deps ai-agent` |
| Re-sync / rotate ICP runtime secrets | `./scripts/connect-icp.sh --rotate` |
| Check OpenSearch live indices | `curl -s http://localhost:9200/_cat/indices?v` |
| Check Web UI API health | `curl -s http://localhost:3000/api/status` |
