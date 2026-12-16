# Enterprise AI Agent & Governance Integration

A **Choreo Labs Integrator 5.1** (Ballerina `2201.14.2`) multi-agent orchestration service exposing **4 durable domain AI agents**, **AI Gateway Prompt + Reply guardrails**, **Human-in-the-Loop (HITL) approval gates**, **Policy RAG**, **typed LLM extraction (`modelProvider->generate()`)**, and the **Showcase Console API** on port `9090`.

---

## Connections Wired in This Integration

| Connection | Type | Target | Role |
|---|---|---|---|
| `modelProvider` | `azure:OpenAiModelProvider` | Azure AI Foundry / OpenAI-compatible | LLM reasoning, parallel tool planning & typed `generate()` |
| `enterpriseMcpToolKit` | `ai:McpToolKit` | `http://mcp-server:9091/mcp` | Consumes all 8 read-only Streamable HTTP MCP tools |
| `esbClient` | `http:Client` | `http://esb-gateway:8290/esb/v1` | Executes approved HITL writes & ESB health/reconciliation |
| `esbXmlClient` | `http:Client` | `http://esb-gateway:8290/esb/xml` | Forwards legacy `<PurchaseOrder>` XML to Synapse XML-to-JSON bridge |
| `backendClient` | `http:Client` | `http://core-backend:8080` | Powers Database Explorer proxy & PostgreSQL audit/receipt persistence |

---

## The 4 Durable Domain AI Agents (`agents.bal`)

All 4 agents share `enterpriseMcpToolKit`, `searchEnterprisePolicies` (SOP Policy RAG), `ai:ShortTermMemory()`, `executeToolCallsInParallel = true`, and automatic session recovery if an upstream model safety filter fires.

| Agent | Domain Scope | Gated Write Tool (`requiresApproval: true`) | Human Approver |
|---|---|---|---|
| `paymentsAgent` | Flagged queues, stuck transfers, duplicate charges, refund SOPs | `escalatePaymentRefund` -> `POST /esb/v1/payments/refunds` | Payments Supervisor |
| `erpAgent` | Hub stockout alerts, replenishment POs, payment-to-PO reconciliation | `createErpPurchaseOrder` -> `POST /esb/v1/erp/purchase-orders`<br/>`reconcilePaymentWithErp` -> `POST /esb/v1/erp/reconcile` | Supply Planner / Finance |
| `lendingAgent` | Parallel Banking + Payments + Insurance risk checks (`DSR <= 40%`) | `submitLoanPreApproval` -> `POST /esb/v1/banking/loans/pre-approve` | Loan Officer |
| `customer360Agent` | Consent-verified 4-domain 360 profile & coverage-gap offers | `issueCustomerOffer` -> `POST /esb/v1/insurance/offers` | Relationship Advisor |

---

## Built-In AI Gateway Guardrails (`guardrails.bal`)

Every prompt and every outgoing reply passes through deterministic policy checks before and after the LLM:

- **Pre-LLM Prompt Shields (1 ms block, 0 tokens):** `PROMPT_INJECTION`, `CYBER_ABUSE`, `OFF_TOPIC_PERSONAL`, `OFF_TOPIC_CRYPTO_BEGGING`, `OFF_TOPIC_UNRELATED`, `CONTENT_LENGTH_EXCEEDED`.
- **Pre-LLM PII Redaction:** `PII_CARD_MASKED`, `PII_TAX_MASKED`, `PII_EMAIL_MASKED`, `PII_PHONE_MASKED` (international `+...` and local `0...` formats).
- **Post-LLM Reply Inspection:** `REPLY_PII_*_MASKED`, `REPLY_URL_STRIPPED` (`[EXTERNAL-URL-BLOCKED]`), `REPLY_POLICY_FLAGGED`, `REPLY_LENGTH_TRIMMED`, or `REPLY_CLEAN`.
- **Persistent Audit Trail:** Every HITL receipt and guardrail event is stored in PostgreSQL (`action_receipts` and `governance_events`).

---

## Key HTTP Endpoints (`:9090`)

| Method & Path | Purpose |
|---|---|
| `GET /` | Serves the React + Vite Showcase Console |
| `GET /api/status` | Live health probe for LLM, ESB latency, 8 MCP tools, and 5,600+ PostgreSQL rows |
| `POST /api/chat` | Runs a selected agent turn with Prompt + Reply guardrails and returns trace steps or HITL approval cards |
| `POST /api/decision` | Resumes a paused durable agent with `APPROVE` or `REJECT` human decision |
| `POST /api/analyze-feedback` | Strictly typed `FeedbackAnalysis` classification via `modelProvider->generate()` |
| `GET /api/audit` | Returns PostgreSQL-persisted HITL action receipts and governance event stream |
| `POST /api/esb/xml-bridge` | Sends raw legacy XML to ESB `POST /esb/xml/purchase-order` |
| `POST /api/mcp/test-tool` | Direct JSON-RPC invocation tester for any of the 8 MCP tools |
