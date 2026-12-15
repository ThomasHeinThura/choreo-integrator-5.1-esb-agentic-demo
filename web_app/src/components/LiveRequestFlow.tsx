import { useState } from "react";
import {
  Check,
  ChevronDown,
  ChevronRight,
  AlertTriangle,
  X,
  RotateCcw,
  ShieldCheck,
  ShieldAlert,
  Receipt
} from "lucide-react";
import type { ActionReceipt, ChatApiResponse, FlowHopState } from "../types";
import { FLOW_NODES } from "../data/config";

interface Props {
  trace: ChatApiResponse | null;
  flowHops: FlowHopState[];
  flowCaption: string;
  busy: boolean;
  receipts: ActionReceipt[];
  onReplay: () => void;
  onOpenGovernance: () => void;
}

function formatJsonPreview(raw: string): { pretty: string; preview: string } {
  try {
    const parsed = JSON.parse(raw);
    const pretty = JSON.stringify(parsed, null, 2);
    const compact = raw.length > 84 ? raw.slice(0, 84) + "..." : raw;
    return { pretty, preview: compact };
  } catch {
    return {
      pretty: raw,
      preview: raw.length > 84 ? raw.slice(0, 84) + "..." : raw
    };
  }
}

function flagPillTone(flag: string): string {
  if (
    flag.includes("INJECTION") ||
    flag.includes("CYBER") ||
    flag.includes("OFF_TOPIC") ||
    flag.includes("POLICY") ||
    flag.includes("EXCEEDED")
  ) {
    return "pill-err";
  }
  if (
    flag.includes("MASKED") ||
    flag.includes("STRIPPED") ||
    flag.includes("TRIMMED") ||
    flag.includes("BYPASSED")
  ) {
    return "pill-warn";
  }
  return "pill-ok";
}

export function LiveRequestFlow({
  trace,
  flowHops,
  flowCaption,
  busy,
  receipts,
  onReplay,
  onOpenGovernance
}: Props) {
  const [openSteps, setOpenSteps] = useState<Record<number, boolean>>({});

  const toggleStep = (idx: number) => {
    setOpenSteps((prev) => ({ ...prev, [idx]: !prev[idx] }));
  };

  return (
    <div className="flex flex-col gap-5 min-w-0 w-full">
      {/* Animated Live Request Flow + Trace Card */}
      <div className="surface-card p-5 min-w-0 w-full overflow-hidden">
        <div className="flex items-start justify-between gap-3 mb-4 min-w-0">
          <div className="min-w-0 flex-1">
            <h3 className="m-0 text-[17px] font-semibold tracking-tight" style={{ color: "var(--ink-primary)" }}>
              Live Request Flow
            </h3>
            <p
              className="m-0 mt-0.5 text-xs leading-snug break-words"
              style={{ color: "var(--ink-muted)" }}
            >
              {flowCaption}
            </p>
          </div>
          <div className="flex items-center gap-2 shrink-0">
            <span className="pill-neutral font-mono-num text-xs font-semibold px-2.5 py-1 rounded-full whitespace-nowrap">
              {trace?.latencyMs != null ? `${trace.latencyMs} ms` : "Idle"}
            </span>
            <button
              type="button"
              onClick={onReplay}
              disabled={busy}
              title="Replay the last request animation"
              className="pressable inline-flex items-center gap-1.5 min-h-[36px] px-3 rounded-[10px] text-xs font-semibold cursor-pointer disabled:opacity-45 disabled:cursor-not-allowed"
              style={{
                background: "var(--bg-secondary)",
                color: "var(--ink-primary)"
              }}
            >
              <RotateCcw className="w-3.5 h-3.5 shrink-0" />
              <span>Replay</span>
            </button>
          </div>
        </div>

        {/* 6-Hop Connected Vertical Pipeline (strict min-w-0 so long MCP names NEVER expand grid) */}
        <div className="flex flex-col mb-4 min-w-0" role="list" aria-label="Animated Request Execution Flow">
          {FLOW_NODES.map((node, idx) => {
            const hop = flowHops[idx] || { idx, state: "idle", desc: node.defaultDesc };
            const isLast = idx === FLOW_NODES.length - 1;
            const st = hop.state;

            let rowBg = "transparent";
            let rowBorder = "transparent";
            let dotBg = "var(--bg-secondary)";
            let dotColor = "var(--ink-muted)";
            let descColor = "var(--ink-muted)";

            if (st === "active") {
              rowBg = "var(--accent-soft)";
              rowBorder = "rgba(0, 102, 255, 0.28)";
              dotBg = "var(--accent)";
              dotColor = "#FFFFFF";
              descColor = "var(--ink-primary)";
            } else if (st === "done") {
              dotBg = "var(--ok)";
              dotColor = "#FFFFFF";
              descColor = "var(--ink-secondary)";
            } else if (st === "warn") {
              rowBg = "var(--warn-soft)";
              rowBorder = "rgba(180, 83, 9, 0.28)";
              dotBg = "var(--warn)";
              dotColor = "#FFFFFF";
              descColor = "var(--warn)";
            } else if (st === "block") {
              rowBg = "var(--err-soft)";
              rowBorder = "rgba(200, 30, 30, 0.28)";
              dotBg = "var(--err)";
              dotColor = "#FFFFFF";
              descColor = "var(--err)";
            }

            return (
              <button
                key={node.id}
                type="button"
                role="listitem"
                onClick={onReplay}
                disabled={busy}
                className={`pressable flex items-stretch gap-3 w-full min-w-0 px-2.5 py-2 rounded-xl text-left cursor-pointer border ${st === "skip" ? "opacity-45" : ""}`}
                style={{
                  background: rowBg,
                  borderColor: rowBorder
                }}
              >
                <div className="flex flex-col items-center w-6 shrink-0">
                  <span
                    className={`w-6 h-6 rounded-full font-mono-num text-[11px] font-bold flex items-center justify-center shrink-0 transition-all ${st === "active" || st === "warn" ? "pulse-active" : ""}`}
                    style={{ background: dotBg, color: dotColor }}
                  >
                    {st === "done" ? (
                      <Check className="w-3.5 h-3.5 stroke-[2.5]" />
                    ) : st === "block" ? (
                      <X className="w-3.5 h-3.5 stroke-[2.5]" />
                    ) : st === "warn" ? (
                      <AlertTriangle className="w-3.5 h-3.5 stroke-[2.5]" />
                    ) : (
                      node.num
                    )}
                  </span>
                  {!isLast && (
                    <span
                      className={`flow-line ${st === "done" ? "is-done" : st === "active" ? "is-active" : ""}`}
                    />
                  )}
                </div>

                <div className="flex-1 min-w-0 pb-1">
                  <div className="flex items-center justify-between gap-2 min-w-0">
                    <strong
                      className="text-[13px] font-semibold truncate"
                      style={{ color: "var(--ink-primary)" }}
                    >
                      {node.name}
                    </strong>
                    <span
                      className="font-mono-num text-[11px] font-semibold px-1.5 py-0.5 rounded-md shrink-0"
                      style={{
                        background: "var(--bg-secondary)",
                        color: "var(--ink-muted)"
                      }}
                    >
                      {node.port}
                    </span>
                  </div>
                  <div
                    className="text-xs leading-snug mt-0.5 break-words line-clamp-2"
                    style={{
                      color: descColor,
                      fontWeight: st === "active" || st === "warn" || st === "block" ? 500 : 400
                    }}
                  >
                    {hop.desc}
                  </div>
                </div>
              </button>
            );
          })}
        </div>

        {/* Guardrail Flags + Collapsible Tool Execution Trace */}
        <div className="flex flex-col gap-2.5 max-h-[340px] overflow-y-auto pr-0.5 min-w-0">
          {!trace ? (
            <div
              className="p-3.5 rounded-xl text-xs leading-relaxed"
              style={{ background: "var(--bg-canvas)", color: "var(--ink-muted)" }}
            >
              Send a prompt or launch a showcase to inspect AI Gateway prompt/reply flags, MCP tool calls, and ESB writes.
            </div>
          ) : (
            <>
              {/* Prompt Guardrail Card */}
              {trace.guardrails && (
                <div className="p-3 rounded-xl min-w-0" style={{ background: "var(--bg-canvas)" }}>
                  <div className="flex items-center gap-1.5 flex-wrap mb-1.5">
                    <span
                      className={`inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-semibold ${trace.guardrails.blocked ? "pill-err" : "pill-ok"}`}
                    >
                      {trace.guardrails.blocked ? (
                        <ShieldAlert className="w-3.5 h-3.5" />
                      ) : (
                        <ShieldCheck className="w-3.5 h-3.5" />
                      )}
                      {trace.guardrails.blocked ? "Blocked at AI Gateway" : "Prompt Guardrail Passed"}
                    </span>
                    {(trace.guardrails.flags || []).map((f) => (
                      <span
                        key={f}
                        className={`${flagPillTone(f)} font-mono-num px-2 py-0.5 rounded-full text-[10.5px] font-semibold`}
                      >
                        {f}
                      </span>
                    ))}
                  </div>
                  <div
                    className="font-mono-num text-[11.5px] leading-relaxed break-words"
                    style={{ color: "var(--ink-secondary)" }}
                  >
                    {(trace.guardrails.checksRun || []).join(" · ")}
                    {trace.guardrails.piiRedacted && trace.guardrails.piiRedacted.length > 0
                      ? ` · Redacted: ${trace.guardrails.piiRedacted.join("; ")}`
                      : ""}
                  </div>
                </div>
              )}

              {/* Reply Guardrail Card */}
              {trace.guardrails?.replyChecks && trace.guardrails.replyChecks.length > 0 && (
                <div className="p-3 rounded-xl min-w-0" style={{ background: "var(--bg-canvas)" }}>
                  <span
                    className={`inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-semibold mb-1 ${trace.guardrails.replyFlagged ? "pill-warn" : "pill-ok"}`}
                  >
                    <ShieldCheck className="w-3.5 h-3.5" />
                    {trace.guardrails.replyFlagged ? "Reply Guardrail Flagged" : "Reply Guardrail Passed"}
                  </span>
                  <div
                    className="font-mono-num text-[11.5px] leading-relaxed break-words"
                    style={{ color: "var(--ink-secondary)" }}
                  >
                    {trace.guardrails.replyChecks.join(" · ")}
                  </div>
                </div>
              )}

              {/* Collapsible Trace Steps */}
              {(trace.traceSteps || []).map((step, i) => {
                const isOpen = !!openSteps[i];
                const { pretty, preview } = formatJsonPreview(step.detail || "");
                const badgeCls =
                  step.stepType === "HITL_GATE"
                    ? "pill-warn"
                    : step.stepType === "AI_GATEWAY_BLOCK"
                      ? "pill-err"
                      : "pill-accent";

                return (
                  <div
                    key={`${step.stepType}-${step.name}-${i}`}
                    className="rounded-xl overflow-hidden min-w-0"
                    style={{ background: "var(--bg-canvas)" }}
                  >
                    <button
                      type="button"
                      onClick={() => toggleStep(i)}
                      className="w-full flex items-center justify-between gap-2 px-3 py-2.5 text-left cursor-pointer hover:opacity-90 min-w-0"
                    >
                      <div className="flex items-center gap-2 min-w-0 flex-1">
                        <span className={`${badgeCls} font-mono-num text-[10.5px] font-semibold px-2 py-0.5 rounded-full shrink-0`}>
                          {step.stepType}
                        </span>
                        <strong
                          className="text-xs font-semibold truncate"
                          style={{ color: "var(--ink-primary)" }}
                        >
                          {step.name}
                        </strong>
                      </div>
                      {isOpen ? (
                        <ChevronDown className="w-4 h-4 shrink-0" style={{ color: "var(--ink-muted)" }} />
                      ) : (
                        <ChevronRight className="w-4 h-4 shrink-0" style={{ color: "var(--ink-muted)" }} />
                      )}
                    </button>
                    {!isOpen ? (
                      <div
                        className="px-3 pb-2.5 font-mono-num text-[11px] truncate"
                        style={{ color: "var(--ink-muted)" }}
                      >
                        {preview}
                      </div>
                    ) : (
                      <pre
                        className="mx-3 mb-3 p-2.5 rounded-lg font-mono-num text-[11px] leading-relaxed overflow-x-auto max-h-48 whitespace-pre-wrap break-all"
                        style={{
                          background: "var(--bg-surface)",
                          color: "var(--ink-primary)",
                          border: "1px solid var(--separator)"
                        }}
                      >
                        {pretty}
                      </pre>
                    )}
                  </div>
                );
              })}

              {(!trace.traceSteps || trace.traceSteps.length === 0) && !trace.guardrails?.blocked && (
                <div
                  className="p-3 rounded-xl text-xs"
                  style={{ background: "var(--bg-canvas)", color: "var(--ink-muted)" }}
                >
                  Direct response (no external tool calls required).
                </div>
              )}
            </>
          )}
        </div>
      </div>

      {/* Committed Receipts Mini-Card */}
      <div className="surface-card p-5 min-w-0 w-full">
        <div className="flex items-center justify-between gap-2 mb-3">
          <div className="flex items-center gap-2 min-w-0">
            <Receipt className="w-4 h-4 shrink-0" style={{ color: "var(--ok)" }} />
            <h3 className="m-0 text-[16px] font-semibold truncate" style={{ color: "var(--ink-primary)" }}>
              Committed Receipts
            </h3>
          </div>
          <button
            type="button"
            onClick={onOpenGovernance}
            className="pressable text-xs font-semibold px-2.5 py-1.5 rounded-lg cursor-pointer shrink-0"
            style={{ color: "var(--accent)", background: "var(--accent-soft)" }}
          >
            Full Audit
          </button>
        </div>

        <div className="flex flex-col gap-2 max-h-[200px] overflow-y-auto min-w-0">
          {receipts.length === 0 ? (
            <div
              className="p-3 rounded-xl text-xs leading-relaxed"
              style={{ background: "var(--bg-canvas)", color: "var(--ink-muted)" }}
            >
              No writes committed yet. Approved HITL actions persist to PostgreSQL and appear here immediately.
            </div>
          ) : (
            receipts.slice(0, 6).map((r) => (
              <div
                key={r.receiptId}
                className="p-3 rounded-xl min-w-0"
                style={{ background: "var(--bg-canvas)" }}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="pill-ok font-mono-num text-[11px] font-semibold px-2 py-0.5 rounded-full">
                    {r.receiptId}
                  </span>
                  <span className="font-mono-num text-[11px]" style={{ color: "var(--ink-muted)" }}>
                    {r.customerId}
                  </span>
                </div>
                <div className="mt-1.5 text-xs font-semibold break-words" style={{ color: "var(--ink-primary)" }}>
                  {r.actionType}
                </div>
                <div className="mt-0.5 font-mono-num text-[11px] break-words" style={{ color: "var(--ink-secondary)" }}>
                  {r.summary}
                </div>
              </div>
            ))
          )}
        </div>
      </div>
    </div>
  );
}
