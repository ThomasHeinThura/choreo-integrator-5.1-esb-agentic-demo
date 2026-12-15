# 5-Minute Live Showcase Guide

Open **http://localhost:9090** (switch between Light and Dark mode in the top-right corner).

## 1. Guided Showcase Entry (30 sec)
- Point to the live system health ribbon: **3,530+ PostgreSQL records**, **ESB Gateway Healthy**, **8 MCP tools**, and **Guardrails ON**.
- Highlight the 5 Guided Showcases on the home screen — each card maps directly to a real enterprise use case.

## 2. Payment Recovery + Human-in-the-Loop (90 sec)
- Click **Run Payment Recovery Showcase** on Showcase 1.
- The **Payments Recovery Agent** reads `TX-88412` (`$12,500`, stuck 5h) via MCP (`:9091`) -> ESB (`:8290`) -> PostgreSQL, cites `PAYMENT-REFUND-SOP-2026`, and pauses at the amber **Human Approval Required** box.
- Click **Approve & Execute via ESB** -> a real `RFND-...` ticket is persisted in PostgreSQL and `TX-88412` updates to `REFUND_ESCALATED`.

## 3. ERP Low-Stock Replenishment & XML-to-JSON ESB Bridge (90 sec)
- Return to **Showcase** and click **Run ERP Replenishment** -> Agent reads `SKU-FLR-25` (`4/15` units at `Central Hub #14`), pauses for Planner approval, and writes a real `PO-2026-...` row via the ESB.
- Open **ESB & MCP** -> click **Transform & Post via ESB** to post raw legacy `<PurchaseOrder>` XML into `/esb/xml/purchase-order`, showing `X-ESB-Engine: Choreo-Labs-ESB-MI-4.7.0` and `X-ESB-Transform: XML-to-JSON-Synapse`.

## 4. AI Gateway Security: Prompt Injection & PII Masking (45 sec)
- Open **Showcase** -> click **Test Prompt Injection Block** (blocked in `1 ms`, `0` LLM calls) and **Test PII Masking** (card, email, and phone masked before reaching the LLM).

## 5. Live Database Explorer & Typed Feedback Triage (45 sec)
- Open **Database** to browse the 3,530+ seeded rows (`Customers`, `Payments`, `ERP Inventory`, `ERP Orders`, `Loans`, `Insurance`), or inject a fresh stuck payment via **+ Simulate Payment**.
- Open **Governance** to run typed `model->generate()` classification and inspect all committed HITL receipts.
