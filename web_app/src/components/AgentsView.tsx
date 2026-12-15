import { useEffect, useRef, useState } from "react";
import { Send, Plus, ShieldAlert, AlertTriangle, CheckCircle2, XCircle, X } from "lucide-react";
import type { ActionReceipt, AgentId, ChatApiResponse, ChatItem, FlowHopState } from "../types";
import { AGENT_LIST, AGENT_MAP } from "../data/config";
import { MarkdownMessage } from "./MarkdownMessage";
import { LiveRequestFlow } from "./LiveRequestFlow";

interface Props {
  activeAgent: AgentId;
  sessionId: string;
  history: ChatItem[];
  lastTrace: ChatApiResponse | null;
  flowHops: FlowHopState[];
  flowCaption: string;
  thinkingStage: string;
  thinkingSeconds: string;
  busy: boolean;
  guide: { title: string; body: string } | null;
  receipts: ActionReceipt[];
  onDismissGuide: () => void;
  onSelectAgent: (id: AgentId) => void;
  onNewSession: () => void;
  onSendChat: (text: string) => Promise<boolean>;
  onDecideHitl: (approvalId: string, outcome: "APPROVE" | "REJECT", reason: string) => void;
  onReplayFlow: () => void;
  onOpenGovernance: () => void;
}

export function AgentsView({
  activeAgent,
  sessionId,
  history,
  lastTrace,
  flowHops,
  flowCaption,
  thinkingStage,
  thinkingSeconds,
  busy,
  guide,
  receipts,
  onDismissGuide,
  onSelectAgent,
  onNewSession,
  onSendChat,
  onDecideHitl,
  onReplayFlow,
  onOpenGovernance
}: Props) {
  const [draft, setDraft] = useState("");
  const [hitlNotes, setHitlNotes] = useState<Record<string, string>>({});
  const streamRef = useRef<HTMLDivElement | null>(null);
  const inputRef = useRef<HTMLInputElement | null>(null);
  const meta = AGENT_MAP[activeAgent];

  useEffect(() => {
    const box = streamRef.current;
    if (box) box.scrollTop = box.scrollHeight;
  }, [history, busy, activeAgent]);

  const handleSubmit = async (explicitText?: string) => {
    if (busy) return;
    const msg = (explicitText ?? draft).trim();
    if (!msg) return;
    if (explicitText === undefined) setDraft("");
    const ok = await onSendChat(msg);
    if (!ok && explicitText === undefined) {
      setDraft(msg); // Restore on network error
    }
    inputRef.current?.focus();
  };

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="max-w-[74ch]">
        <h1
          className="m-0 text-[26px] sm:text-[32px] font-bold tracking-[-0.025em] leading-[1.18]"
          style={{ color: "var(--ink-primary)" }}
        >
          AI Agents &amp; Human-in-the-Loop Controls
        </h1>
        <p className="m-0 mt-2 text-[16px] leading-[1.55]" style={{ color: "var(--ink-secondary)" }}>
          Inspect live multi-system tool calls through MCP and the ESB. Every state-changing write pauses automatically for human approval before committing to PostgreSQL.
        </p>
      </div>

      {/* Contextual Showcase Guide Banner */}
      {guide && (
        <div
          className="px-5 py-3.5 rounded-2xl flex items-center justify-between gap-4"
          style={{ background: "var(--accent-soft)" }}
          role="status"
        >
          <div className="min-w-0">
            <strong className="block text-[14px] font-semibold" style={{ color: "var(--accent)" }}>
              {guide.title}
            </strong>
            <span className="text-[13px]" style={{ color: "var(--ink-primary)" }}>
              {guide.body}
            </span>
          </div>
          <button
            type="button"
            onClick={onDismissGuide}
            className="pressable inline-flex items-center gap-1 min-h-[36px] px-3 rounded-lg text-xs font-semibold cursor-pointer shrink-0"
            style={{ color: "var(--accent)" }}
          >
            <X className="w-3.5 h-3.5" />
            <span>Dismiss</span>
          </button>
        </div>
      )}

      {/* 4 Domain Agent Selector Pills */}
      <div className="flex flex-wrap gap-2" role="tablist" aria-label="Domain Agents">
        {AGENT_LIST.map((a) => {
          const active = a.id === activeAgent;
          return (
            <button
              key={a.id}
              type="button"
              role="tab"
              aria-selected={active}
              disabled={busy}
              onClick={() => onSelectAgent(a.id)}
              className="pressable min-h-[44px] px-4 rounded-full text-[14px] font-medium cursor-pointer border disabled:opacity-50"
              style={{
                background: active ? "var(--accent)" : "var(--bg-surface)",
                borderColor: active ? "var(--accent)" : "var(--separator-strong)",
                color: active ? "var(--accent-ink)" : "var(--ink-secondary)",
                fontWeight: active ? 600 : 500
              }}
            >
              {a.tabLabel}
            </button>
          );
        })}
      </div>

      {/* Bulletproof Locked Split Grid — minmax(0, ...) guarantees chat NEVER gets crushed */}
      <div className="grid grid-cols-1 lg:grid-cols-[minmax(0,1.45fr)_minmax(0,0.95fr)] gap-6 items-start">
        {/* LEFT PANE: Full-Height Chat Studio */}
        <div className="surface-card p-5 flex flex-col min-w-0 w-full h-[680px] lg:h-[740px]">
          {/* Single-Row Header (Title truncates cleanly, New Session stays right) */}
          <div className="flex items-center justify-between gap-3 mb-4 shrink-0 min-w-0">
            <div className="min-w-0 flex-1">
              <h2
                className="m-0 text-[19px] font-semibold tracking-[-0.015em] truncate"
                style={{ color: "var(--ink-primary)" }}
              >
                {meta.title}
              </h2>
              <div className="font-mono-num text-xs mt-0.5 truncate" style={{ color: "var(--ink-muted)" }}>
                session: {sessionId}
              </div>
            </div>
            <button
              type="button"
              onClick={onNewSession}
              disabled={busy}
              className="pressable inline-flex items-center gap-1.5 min-h-[40px] px-3.5 rounded-xl text-[13px] font-semibold cursor-pointer shrink-0 disabled:opacity-45"
              style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
            >
              <Plus className="w-4 h-4" />
              <span>New Session</span>
            </button>
          </div>

          {/* Quick Prompt Chips */}
          <div className="flex flex-wrap gap-2 mb-4 shrink-0">
            {meta.chips.map((c) => {
              const chipBg =
                c.tone === "err"
                  ? "var(--err-soft)"
                  : c.tone === "warn"
                    ? "var(--warn-soft)"
                    : "var(--bg-secondary)";
              const chipColor =
                c.tone === "err"
                  ? "var(--err)"
                  : c.tone === "warn"
                    ? "var(--warn)"
                    : "var(--ink-primary)";
              return (
                <button
                  key={c.label}
                  type="button"
                  disabled={busy}
                  onClick={() => handleSubmit(c.text)}
                  className="pressable inline-flex items-center gap-1.5 min-h-[38px] px-3.5 rounded-full text-[12.5px] font-medium cursor-pointer disabled:opacity-45 disabled:cursor-not-allowed"
                  style={{ background: chipBg, color: chipColor }}
                >
                  {c.tone === "err" && <ShieldAlert className="w-3.5 h-3.5 shrink-0" />}
                  {c.tone === "warn" && <AlertTriangle className="w-3.5 h-3.5 shrink-0" />}
                  <span>{c.label}</span>
                </button>
              );
            })}
          </div>

          {/* Scrollable Chat Stream */}
          <div
            ref={streamRef}
            aria-live="polite"
            className="flex-1 min-h-0 overflow-y-auto p-4 rounded-xl flex flex-col gap-4"
            style={{ background: "var(--bg-canvas)" }}
          >
            {history.length === 0 && !busy && (
              <div
                className="m-auto max-w-[44ch] text-center text-[15px] leading-relaxed"
                style={{ color: "var(--ink-muted)" }}
              >
                Choose a quick prompt above or type your own question below to run the live Choreo Labs Integrator 5.1 agent.
              </div>
            )}

            {history.map((item) => {
              if (item.kind === "hitl") {
                return (
                  <div key={item.id} className="flex flex-col gap-3 w-full min-w-0">
                    {item.requests.map((req) => (
                      <div
                        key={req.id}
                        className="rounded-2xl p-4 min-w-0"
                        style={{
                          background: "var(--bg-surface)",
                          border: "2px solid var(--warn)",
                          boxShadow: "var(--shadow-md)"
                        }}
                      >
                        <div className="flex items-center justify-between gap-2 flex-wrap mb-1.5">
                          <strong className="text-[15px] font-semibold" style={{ color: "var(--ink-primary)" }}>
                            Human Approval Required · {req.toolName}
                          </strong>
                          <span
                            className={`px-2.5 py-0.5 rounded-full text-xs font-semibold ${item.resolved ? "pill-ok" : "pill-warn"}`}
                          >
                            {item.resolved ? "Resolved" : "Awaiting Sign-Off"}
                          </span>
                        </div>
                        <p className="m-0 text-[13px] mb-2.5" style={{ color: "var(--ink-secondary)" }}>
                          {req.toolDescription}
                        </p>
                        <pre
                          className="m-0 p-3 rounded-xl font-mono-num text-xs overflow-x-auto whitespace-pre-wrap break-words"
                          style={{ background: "var(--bg-canvas)", color: "var(--ink-primary)" }}
                        >
                          {JSON.stringify(req.arguments, null, 2)}
                        </pre>
                        <div className="flex flex-wrap gap-2.5 mt-3">
                          <input
                            type="text"
                            value={hitlNotes[req.id] || ""}
                            onChange={(e) => setHitlNotes((prev) => ({ ...prev, [req.id]: e.target.value }))}
                            disabled={item.resolved || busy}
                            placeholder="Optional reviewer note (e.g., Verified clearing log)..."
                            className="flex-1 min-w-[200px] min-h-[44px] px-3.5 rounded-xl text-[14px] border disabled:opacity-50"
                            style={{
                              background: "var(--bg-input)",
                              borderColor: "var(--separator-strong)",
                              color: "var(--ink-primary)"
                            }}
                          />
                          <button
                            type="button"
                            disabled={item.resolved || busy}
                            onClick={() => onDecideHitl(req.id, "APPROVE", (hitlNotes[req.id] || "").trim())}
                            className="pressable inline-flex items-center gap-1.5 min-h-[44px] px-4 rounded-xl text-[13.5px] font-semibold text-white cursor-pointer disabled:opacity-45"
                            style={{ background: "var(--ok)" }}
                          >
                            <CheckCircle2 className="w-4 h-4" />
                            <span>Approve &amp; Execute via ESB</span>
                          </button>
                          <button
                            type="button"
                            disabled={item.resolved || busy}
                            onClick={() => onDecideHitl(req.id, "REJECT", (hitlNotes[req.id] || "").trim())}
                            className="pressable inline-flex items-center gap-1.5 min-h-[44px] px-4 rounded-xl text-[13.5px] font-semibold cursor-pointer disabled:opacity-45"
                            style={{ background: "var(--err-soft)", color: "var(--err)" }}
                          >
                            <XCircle className="w-4 h-4" />
                            <span>Reject</span>
                          </button>
                        </div>
                      </div>
                    ))}
                  </div>
                );
              }

              const isFull = item.role === "blocked" || item.role === "notice";
              const isUser = item.role === "user";

              return (
                <div
                  key={item.id}
                  className={`flex flex-col gap-1 min-w-0 ${
                    isFull
                      ? "self-stretch w-full"
                      : isUser
                        ? "self-end items-end max-w-[85%]"
                        : "self-start items-start max-w-[94%]"
                  }`}
                >
                  {!isFull && (
                    <div
                      className="text-[11px] font-semibold px-1.5"
                      style={{ color: "var(--ink-muted)" }}
                    >
                      {isUser ? "You" : meta.shortName}
                      {item.time ? ` · ${item.time}` : ""}
                    </div>
                  )}

                  <div
                    className={`px-4 py-3 text-[15px] leading-[1.55] min-w-0 max-w-full ${
                      isUser
                        ? "rounded-[18px] rounded-br-[6px] text-white"
                        : item.role === "blocked"
                          ? "rounded-xl font-medium"
                          : item.role === "notice"
                            ? "rounded-xl font-medium"
                            : "rounded-[18px] rounded-bl-[6px] w-full"
                    }`}
                    style={
                      isUser
                        ? { background: "var(--accent)" }
                        : item.role === "blocked"
                          ? { background: "var(--err-soft)", color: "var(--err)" }
                          : item.role === "notice"
                            ? { background: "var(--warn-soft)", color: "var(--warn)" }
                            : { background: "var(--bg-surface)", color: "var(--ink-primary)", boxShadow: "var(--shadow-sm)" }
                    }
                  >
                    {item.role === "agent" ? (
                      <MarkdownMessage content={item.text} />
                    ) : (
                      <div className="break-words whitespace-pre-wrap">{item.text}</div>
                    )}
                    {item.meta && (
                      <div
                        className="font-mono-num text-[11px] mt-2 pt-2"
                        style={{
                          color: isUser ? "rgba(255,255,255,0.78)" : "var(--ink-muted)",
                          borderTop: `1px solid ${isUser ? "rgba(255,255,255,0.18)" : "var(--separator)"}`
                        }}
                      >
                        {item.meta}
                      </div>
                    )}
                  </div>
                </div>
              );
            })}

            {/* Animated Thinking Bubble */}
            {busy && (
              <div className="flex flex-col gap-1 self-start items-start">
                <div className="text-[11px] font-semibold px-1.5" style={{ color: "var(--ink-muted)" }}>
                  {meta.shortName} · Working
                </div>
                <div
                  role="status"
                  className="inline-flex items-center gap-3 px-4 py-3 rounded-[18px] rounded-bl-[6px]"
                  style={{ background: "var(--bg-surface)", boxShadow: "var(--shadow-sm)" }}
                >
                  <span className="inline-flex items-center gap-1" aria-hidden="true">
                    <span className="typing-dot w-1.5 h-1.5 rounded-full" style={{ background: "var(--accent)" }} />
                    <span className="typing-dot w-1.5 h-1.5 rounded-full" style={{ background: "var(--accent)" }} />
                    <span className="typing-dot w-1.5 h-1.5 rounded-full" style={{ background: "var(--accent)" }} />
                  </span>
                  <span className="text-[13px] font-medium" style={{ color: "var(--ink-primary)" }}>
                    {thinkingStage}
                  </span>
                  <span className="font-mono-num text-xs" style={{ color: "var(--ink-muted)" }}>
                    {thinkingSeconds}
                  </span>
                </div>
              </div>
            )}
          </div>

          {/* Pinned Bottom Composer */}
          <form
            onSubmit={(e) => {
              e.preventDefault();
              handleSubmit();
            }}
            className="flex items-center gap-3 mt-4 shrink-0 min-w-0"
          >
            <label htmlFor="chat-input" className="sr-only">
              Message for enterprise AI agent
            </label>
            <input
              ref={inputRef}
              id="chat-input"
              type="text"
              value={draft}
              onChange={(e) => setDraft(e.target.value)}
              disabled={busy}
              placeholder="Ask about CUST-1001, low-stock SKUs, loan pre-checks, or test a guardrail..."
              className="flex-1 min-w-0 min-h-[48px] px-4 rounded-xl text-[15px] border disabled:opacity-55"
              style={{
                background: "var(--bg-input)",
                borderColor: "var(--separator-strong)",
                color: "var(--ink-primary)"
              }}
            />
            <button
              type="submit"
              disabled={busy || !draft.trim()}
              className="pressable inline-flex items-center justify-center gap-2 min-h-[48px] px-5 rounded-[14px] text-[15px] font-semibold cursor-pointer shrink-0 disabled:opacity-45 disabled:cursor-not-allowed"
              style={{ background: "var(--accent)", color: "var(--accent-ink)" }}
            >
              <Send className="w-4 h-4" />
              <span>{busy ? "Working..." : "Send"}</span>
            </button>
          </form>
        </div>

        {/* RIGHT PANE: Animated Flow Visualizer + Collapsible Trace + Receipts */}
        <LiveRequestFlow
          trace={lastTrace}
          flowHops={flowHops}
          flowCaption={flowCaption}
          busy={busy}
          receipts={receipts}
          onReplay={onReplayFlow}
          onOpenGovernance={onOpenGovernance}
        />
      </div>
    </div>
  );
}
