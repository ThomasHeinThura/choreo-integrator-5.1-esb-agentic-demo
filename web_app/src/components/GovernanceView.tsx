import { useState } from "react";
import { RefreshCw, Sparkles } from "lucide-react";
import type { AuditResponse, FeedbackApiResponse } from "../types";

interface Props {
  audit: AuditResponse;
  guardrailsEnabled: boolean;
  onRefreshAudit: () => void;
}

export function GovernanceView({ audit, guardrailsEnabled, onRefreshAudit }: Props) {
  const [fbText, setFbText] = useState(
    "Fast checkout and helpful staff at Central Hub #14, but Organic Bakery Flour 25kg was almost out of stock."
  );
  const [fbBusy, setFbBusy] = useState(false);
  const [fbResult, setFbResult] = useState<FeedbackApiResponse | null>(null);
  const [fbError, setFbError] = useState<string | null>(null);

  const analyze = async () => {
    setFbBusy(true);
    setFbError(null);
    try {
      const data: FeedbackApiResponse = await fetch("/api/analyze-feedback", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ text: fbText, guardrailsEnabled })
      }).then((r) => r.json());
      setFbResult(data);
      onRefreshAudit();
    } catch (err) {
      setFbError((err as Error).message);
    } finally {
      setFbBusy(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="max-w-[74ch]">
        <h1 className="m-0 text-[26px] sm:text-[32px] font-bold tracking-[-0.025em]" style={{ color: "var(--ink-primary)" }}>
          Typed Feedback Triage &amp; Governance Audit
        </h1>
        <p className="m-0 mt-2 text-[16px] leading-[1.55]" style={{ color: "var(--ink-secondary)" }}>
          Demonstrate strictly typed LLM extraction with zero JSON parsing code alongside the PostgreSQL-persisted audit log of every HITL approval, ESB write, and AI Gateway block.
        </p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)] gap-6 items-start">
        {/* Left: Typed Feedback API */}
        <div className="surface-card p-6 min-w-0">
          <div className="flex items-center justify-between gap-2 mb-2">
            <h2 className="m-0 text-[20px] font-semibold" style={{ color: "var(--ink-primary)" }}>
              Typed Classification API
            </h2>
            <span className="pill-neutral font-mono-num text-xs font-semibold px-2.5 py-1 rounded-full">
              {fbResult?.latencyMs != null ? `${fbResult.latencyMs} ms` : "Idle"}
            </span>
          </div>
          <p className="m-0 mb-4 text-[14px]" style={{ color: "var(--ink-secondary)" }}>
            Calls Ballerina <code className="font-mono-num text-xs">modelProvider-&gt;generate()</code> returning a compile-time typed <code className="font-mono-num text-xs">FeedbackAnalysis</code> record.
          </p>

          <div className="flex flex-wrap gap-2 mb-3">
            <button
              type="button"
              onClick={() =>
                setFbText("Fast checkout and helpful staff at Central Hub #14, but Organic Bakery Flour 25kg was almost out of stock.")
              }
              className="pressable min-h-[38px] px-3.5 rounded-full text-xs font-medium cursor-pointer"
              style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
            >
              ERP Stock Alert
            </button>
            <button
              type="button"
              onClick={() =>
                setFbText("My B2B transfer TX-88412 for $12,500 has been stuck in settlement for 5 hours and our supplier is waiting!")
              }
              className="pressable min-h-[38px] px-3.5 rounded-full text-xs font-medium cursor-pointer"
              style={{ background: "var(--warn-soft)", color: "var(--warn)" }}
            >
              Stuck B2B Transfer
            </button>
            <button
              type="button"
              onClick={() =>
                setFbText("Applied for SME working capital loan LN-2026-441; relationship manager was helpful and we are awaiting credit committee sign-off.")
              }
              className="pressable min-h-[38px] px-3.5 rounded-full text-xs font-medium cursor-pointer"
              style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
            >
              SME Credit Inquiry
            </button>
          </div>

          <textarea
            value={fbText}
            onChange={(e) => setFbText(e.target.value)}
            aria-label="Feedback text to classify"
            className="w-full min-h-[120px] p-3.5 rounded-xl text-[15px] leading-relaxed border resize-y"
            style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
          />

          <div className="flex justify-end mt-4">
            <button
              type="button"
              disabled={fbBusy}
              onClick={analyze}
              className="pressable inline-flex items-center gap-2 min-h-[48px] px-5 rounded-[14px] text-[15px] font-semibold cursor-pointer disabled:opacity-45"
              style={{ background: "var(--accent)", color: "var(--accent-ink)" }}
            >
              <Sparkles className="w-4 h-4" />
              <span>{fbBusy ? "Classifying..." : "Classify with model->generate()"}</span>
            </button>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 my-4">
            <div className="p-3.5 rounded-xl" style={{ background: "var(--bg-canvas)" }}>
              <span className="block text-xs mb-1" style={{ color: "var(--ink-muted)" }}>Sentiment</span>
              <strong className="text-[16px]" style={{ color: "var(--ink-primary)" }}>
                {fbResult?.analysis ? `${fbResult.analysis.sentiment} (${Math.round(fbResult.analysis.confidence * 100)}%)` : "—"}
              </strong>
            </div>
            <div className="p-3.5 rounded-xl" style={{ background: "var(--bg-canvas)" }}>
              <span className="block text-xs mb-1" style={{ color: "var(--ink-muted)" }}>Domain</span>
              <strong className="text-[16px]" style={{ color: "var(--ink-primary)" }}>
                {fbResult?.analysis?.businessUnit || "—"}
              </strong>
            </div>
            <div className="p-3.5 rounded-xl" style={{ background: "var(--bg-canvas)" }}>
              <span className="block text-xs mb-1" style={{ color: "var(--ink-muted)" }}>Urgency</span>
              <strong className="text-[16px]" style={{ color: "var(--ink-primary)" }}>
                {fbResult?.analysis?.urgency || "—"}
              </strong>
            </div>
          </div>

          <pre
            className="m-0 p-4 rounded-xl font-mono-num text-xs leading-relaxed overflow-x-auto max-h-[260px] whitespace-pre-wrap break-words"
            style={{ background: "var(--bg-canvas)", color: "var(--ink-primary)" }}
          >
            {fbError ? `Error: ${fbError}` : fbResult ? JSON.stringify(fbResult, null, 2) : "// Typed FeedbackAnalysis JSON will appear here"}
          </pre>
        </div>

        {/* Right: Persistent Audit Trail & HITL Receipts */}
        <div className="surface-card p-6 min-w-0">
          <div className="flex items-center justify-between gap-2 mb-4">
            <h2 className="m-0 text-[20px] font-semibold" style={{ color: "var(--ink-primary)" }}>
              Audit Trail &amp; HITL Receipts
            </h2>
            <button
              type="button"
              onClick={onRefreshAudit}
              className="pressable inline-flex items-center gap-1.5 min-h-[40px] px-3.5 rounded-xl text-xs font-semibold cursor-pointer"
              style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
            >
              <RefreshCw className="w-3.5 h-3.5" />
              <span>Refresh</span>
            </button>
          </div>

          <h3 className="m-0 mb-2 text-xs font-semibold uppercase tracking-wider" style={{ color: "var(--ink-muted)" }}>
            Committed Action Receipts ({audit.receipts.length})
          </h3>
          <div className="flex flex-col gap-2.5 max-h-[260px] overflow-y-auto mb-6">
            {audit.receipts.length === 0 ? (
              <div className="p-3.5 rounded-xl text-xs" style={{ background: "var(--bg-canvas)", color: "var(--ink-muted)" }}>
                No committed HITL action receipts yet.
              </div>
            ) : (
              audit.receipts.map((r) => (
                <div key={r.receiptId} className="p-3.5 rounded-xl" style={{ background: "var(--bg-canvas)" }}>
                  <div className="flex items-center justify-between gap-2">
                    <span className="pill-ok font-mono-num text-[11px] font-semibold px-2.5 py-0.5 rounded-full">
                      {r.receiptId}
                    </span>
                    <span className="font-mono-num text-xs" style={{ color: "var(--ink-muted)" }}>
                      {r.customerId}
                    </span>
                  </div>
                  <div className="mt-1.5 text-xs font-semibold" style={{ color: "var(--ink-primary)" }}>
                    {r.actionType}
                  </div>
                  <div className="mt-0.5 font-mono-num text-[11.5px] break-words" style={{ color: "var(--ink-secondary)" }}>
                    {r.summary}
                  </div>
                  <details className="mt-2">
                    <summary className="text-[11px] font-semibold cursor-pointer" style={{ color: "var(--accent)" }}>
                      Inspect Receipt JSON
                    </summary>
                    <pre
                      className="mt-2 mb-0 p-2.5 rounded-lg font-mono-num text-[11px] overflow-x-auto whitespace-pre-wrap break-all"
                      style={{ background: "var(--bg-surface)", color: "var(--ink-primary)" }}
                    >
                      {JSON.stringify(r.details, null, 2)}
                    </pre>
                  </details>
                </div>
              ))
            )}
          </div>

          <h3 className="m-0 mb-2 text-xs font-semibold uppercase tracking-wider" style={{ color: "var(--ink-muted)" }}>
            Governance Event Stream ({audit.events.length})
          </h3>
          <div className="flex flex-col gap-2.5 max-h-[300px] overflow-y-auto">
            {audit.events.length === 0 ? (
              <div className="p-3.5 rounded-xl text-xs" style={{ background: "var(--bg-canvas)", color: "var(--ink-muted)" }}>
                No governance events recorded yet.
              </div>
            ) : (
              audit.events.map((ev) => {
                const cls = ev.eventType.includes("BLOCK")
                  ? "pill-err"
                  : ev.eventType.includes("PAUSED") || ev.eventType.includes("FLAGGED")
                    ? "pill-warn"
                    : "pill-accent";
                return (
                  <div key={ev.eventId} className="p-3 rounded-xl" style={{ background: "var(--bg-canvas)" }}>
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className={`${cls} font-mono-num text-[10.5px] font-semibold px-2 py-0.5 rounded-full`}>
                        {ev.eventType}
                      </span>
                      <span className="font-mono-num text-[11px]" style={{ color: "var(--ink-muted)" }}>
                        {ev.timestamp} · [{ev.agentId}]
                      </span>
                    </div>
                    <div className="mt-1 font-mono-num text-[11.5px] break-words" style={{ color: "var(--ink-secondary)" }}>
                      {ev.summary}
                    </div>
                  </div>
                );
              })
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
