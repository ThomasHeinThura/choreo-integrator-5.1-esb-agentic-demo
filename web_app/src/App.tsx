import { useCallback, useEffect, useRef, useState } from "react";
import { Moon, Sun } from "lucide-react";
import type {
  AgentId,
  AuditResponse,
  ChatApiResponse,
  ChatItem,
  DatasetId,
  FlowHopState,
  StatusResponse,
  ThemeMode,
  ViewId
} from "./types";
import {
  AGENT_MAP,
  buildFlowPlanFromResponse,
  FLOW_NODES,
  newSid,
  nowTimeLabel
} from "./data/config";
import { ShowcaseView } from "./components/ShowcaseView";
import { AgentsView } from "./components/AgentsView";
import { EsbMcpView } from "./components/EsbMcpView";
import { DatabaseView } from "./components/DatabaseView";
import { GovernanceView } from "./components/GovernanceView";

const STORAGE_KEY = "choreo-demo-state-v3";

const NAV_TABS: { id: ViewId; label: string }[] = [
  { id: "showcase", label: "Showcase" },
  { id: "agents", label: "AI Agents" },
  { id: "esb", label: "ESB & MCP" },
  { id: "database", label: "Database" },
  { id: "governance", label: "Governance" }
];

function idleHops(): FlowHopState[] {
  return FLOW_NODES.map((n, idx) => ({ idx, state: "idle", desc: n.defaultDesc }));
}

function makeId(): string {
  return Math.random().toString(36).slice(2, 10) + "-" + Date.now().toString(36);
}

interface PersistedState {
  view: ViewId;
  agent: AgentId;
  dataset: DatasetId;
  guardrailsEnabled: boolean;
  sessions: Record<AgentId, string>;
  histories: Record<AgentId, ChatItem[]>;
  lastTraces: Record<AgentId, ChatApiResponse | null>;
}

function loadInitialState(): PersistedState {
  const defaults: PersistedState = {
    view: "showcase",
    agent: "payments",
    dataset: "customers",
    guardrailsEnabled: true,
    sessions: {
      payments: newSid("pay"),
      erp: newSid("erp"),
      lending: newSid("lnd"),
      customer360: newSid("c360")
    },
    histories: { payments: [], erp: [], lending: [], customer360: [] },
    lastTraces: { payments: null, erp: null, lending: null, customer360: null }
  };

  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const saved = JSON.parse(raw);
      if (["showcase", "agents", "esb", "database", "governance"].includes(saved.view)) {
        defaults.view = saved.view;
      }
      if (["payments", "erp", "lending", "customer360"].includes(saved.agent)) {
        defaults.agent = saved.agent;
      }
      if (["customers", "payments", "inventory", "orders", "loans", "policies"].includes(saved.dataset)) {
        defaults.dataset = saved.dataset;
      }
      if (typeof saved.guardrailsEnabled === "boolean") {
        defaults.guardrailsEnabled = saved.guardrailsEnabled;
      }
      if (saved.sessions) {
        (["payments", "erp", "lending", "customer360"] as AgentId[]).forEach((k) => {
          if (typeof saved.sessions[k] === "string" && saved.sessions[k]) {
            defaults.sessions[k] = saved.sessions[k];
          }
        });
      }
      if (saved.histories) {
        (["payments", "erp", "lending", "customer360"] as AgentId[]).forEach((k) => {
          if (Array.isArray(saved.histories[k])) {
            defaults.histories[k] = saved.histories[k].slice(-40);
          }
        });
      }
      if (saved.lastTraces) {
        (["payments", "erp", "lending", "customer360"] as AgentId[]).forEach((k) => {
          if (saved.lastTraces[k]) defaults.lastTraces[k] = saved.lastTraces[k];
        });
      }
    }
  } catch {
    // Fallback cleanly
  }

  const urlView = new URLSearchParams(window.location.search).get("view") as ViewId | null;
  if (urlView && ["showcase", "agents", "esb", "database", "governance"].includes(urlView)) {
    defaults.view = urlView;
  }

  return defaults;
}

function getInitialTheme(): ThemeMode {
  const param = new URLSearchParams(window.location.search).get("theme");
  if (param === "light" || param === "dark") return param;
  const saved = localStorage.getItem("choreo-demo-theme");
  if (saved === "light" || saved === "dark") return saved;
  return window.matchMedia?.("(prefers-color-scheme: dark)").matches ? "dark" : "light";
}

export function App() {
  const initial = useRef<PersistedState | null>(null);
  if (!initial.current) initial.current = loadInitialState();

  const [theme, setTheme] = useState<ThemeMode>(getInitialTheme);
  const [view, setView] = useState<ViewId>(initial.current.view);
  const [activeAgent, setActiveAgent] = useState<AgentId>(initial.current.agent);
  const [dataset, setDataset] = useState<DatasetId>(initial.current.dataset);
  const [dbStatusFilter, setDbStatusFilter] = useState("");
  const [guardrailsEnabled, setGuardrailsEnabled] = useState<boolean>(initial.current.guardrailsEnabled);

  const [sessions, setSessions] = useState<Record<AgentId, string>>(initial.current.sessions);
  const [histories, setHistories] = useState<Record<AgentId, ChatItem[]>>(initial.current.histories);
  const [lastTraces, setLastTraces] = useState<Record<AgentId, ChatApiResponse | null>>(initial.current.lastTraces);

  const [guide, setGuide] = useState<{ title: string; body: string } | null>(null);
  const [busy, setBusy] = useState(false);
  const [thinkingStage, setThinkingStage] = useState("Routing through AI Gateway...");
  const [thinkingSeconds, setThinkingSeconds] = useState("0.0s");

  const [flowHops, setFlowHops] = useState<FlowHopState[]>(() => {
    const saved = initial.current!.lastTraces[initial.current!.agent];
    return saved ? buildFlowPlanFromResponse(saved).hops : idleHops();
  });
  const [flowCaption, setFlowCaption] = useState<string>(() => {
    const saved = initial.current!.lastTraces[initial.current!.agent];
    return saved
      ? buildFlowPlanFromResponse(saved).caption
      : "Click any prompt or showcase to watch data travel live";
  });

  const [status, setStatus] = useState<StatusResponse | null>(null);
  const [statusError, setStatusError] = useState(false);
  const [audit, setAudit] = useState<AuditResponse>({ receipts: [], events: [] });
  const [xmlTrigger, setXmlTrigger] = useState(0);

  const flowTimersRef = useRef<number[]>([]);
  const thinkingTimerRef = useRef<number | null>(null);

  const clearFlowTimers = useCallback(() => {
    flowTimersRef.current.forEach((id) => window.clearTimeout(id));
    flowTimersRef.current = [];
  }, []);

  // Consume deep-link ?view= / ?theme= once on mount so browser refresh respects latest tab/theme
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    if (params.has("view") || params.has("theme")) {
      params.delete("view");
      params.delete("theme");
      const nextUrl = window.location.pathname + (params.toString() ? `?${params.toString()}` : "") + window.location.hash;
      window.history.replaceState({}, "", nextUrl);
    }
  }, []);

  // Theme sync
  useEffect(() => {
    document.documentElement.setAttribute("data-theme", theme);
    localStorage.setItem("choreo-demo-theme", theme);
  }, [theme]);

  // Persist state to localStorage
  useEffect(() => {
    try {
      const payload: PersistedState = {
        view,
        agent: activeAgent,
        dataset,
        guardrailsEnabled,
        sessions,
        histories,
        lastTraces
      };
      localStorage.setItem(STORAGE_KEY, JSON.stringify(payload));
    } catch {
      // Ignore storage quota errors
    }
  }, [view, activeAgent, dataset, guardrailsEnabled, sessions, histories, lastTraces]);

  const refreshStatus = useCallback(async () => {
    try {
      const data: StatusResponse = await fetch("/api/status").then((r) => r.json());
      setStatus(data);
      setStatusError(false);
    } catch {
      setStatusError(true);
    }
  }, []);

  const refreshAudit = useCallback(async () => {
    try {
      const data: AuditResponse = await fetch("/api/audit").then((r) => r.json());
      setAudit({ receipts: data.receipts || [], events: data.events || [] });
    } catch {
      // ignore transient error
    }
  }, []);

  useEffect(() => {
    refreshStatus();
    refreshAudit();
    return () => {
      clearFlowTimers();
      if (thinkingTimerRef.current) window.clearInterval(thinkingTimerRef.current);
    };
  }, [refreshStatus, refreshAudit, clearFlowTimers]);

  // Update right-side flow visualizer when switching active agent while idle
  useEffect(() => {
    if (busy) return;
    clearFlowTimers();
    const tr = lastTraces[activeAgent];
    if (tr) {
      const plan = buildFlowPlanFromResponse(tr);
      setFlowHops(plan.hops);
      setFlowCaption(plan.caption);
    } else {
      setFlowHops(idleHops());
      setFlowCaption("Click any prompt or showcase to watch data travel live");
    }
  }, [activeAgent, lastTraces, busy, clearFlowTimers]);

  const startLiveFlowAnimation = useCallback(
    (targetAgent: AgentId, isDecision: boolean) => {
      clearFlowTimers();
      setFlowHops(idleHops());
      const agentShort = AGENT_MAP[targetAgent].shortName;
      const stages = isDecision
        ? [
            { delay: 0, idx: 0, caption: "Step 1: Sending human decision to runtime", desc: "Signed approval decision submitted" },
            { delay: 220, idx: 2, caption: "Step 2: Resuming paused durable agent", desc: `${agentShort} resuming paused tool call` },
            { delay: 500, idx: 4, caption: "Step 3: Mediating write through ESB (:8290)", desc: "Posting approved payload through Synapse ESB" },
            { delay: 950, idx: 5, caption: "Step 4: Committing transaction to PostgreSQL", desc: "Writing record & audit receipt to :5439" }
          ]
        : [
            { delay: 0, idx: 0, caption: "Step 1: Prompt dispatched from Console (:9090)", desc: "Sending message to Choreo Labs runtime" },
            { delay: 220, idx: 1, caption: "Step 2: Scanning at AI Gateway Guardrails", desc: "Checking prompt injection, cyber, off-topic & PII" },
            { delay: 520, idx: 2, caption: `Step 3: ${agentShort} planning tool calls`, desc: "Evaluating SOP policy & selecting MCP tools" },
            { delay: 1100, idx: 3, caption: "Step 4: Invoking MCP Tool Server (:9091)", desc: "Executing read-only Streamable HTTP tools" },
            { delay: 1850, idx: 4, caption: "Step 5: Routing via ESB Gateway (:8290)", desc: "Fetching live enterprise rows from PostgreSQL" }
          ];

      stages.forEach((st) => {
        const tid = window.setTimeout(() => {
          setFlowHops((prev) =>
            prev.map((h) => {
              if (h.idx < st.idx) {
                return isDecision && (h.idx === 1 || h.idx === 3)
                  ? { ...h, state: "skip" }
                  : { ...h, state: "done" };
              }
              if (h.idx === st.idx) {
                return { ...h, state: "active", desc: st.desc };
              }
              return h;
            })
          );
          setFlowCaption(st.caption);
          setThinkingStage(st.caption);
        }, st.delay);
        flowTimersRef.current.push(tid);
      });
    },
    [clearFlowTimers]
  );

  const replayFlow = useCallback(() => {
    if (busy) return;
    clearFlowTimers();
    const targetTrace: ChatApiResponse = lastTraces[activeAgent] || {
      status: "AWAITING_APPROVAL",
      agentId: activeAgent,
      sessionId: sessions[activeAgent],
      latencyMs: 1200,
      guardrails: { enabled: true, blocked: false, piiRedacted: [], checksRun: ["Prompt Injection Shield", "PII Masking"] },
      traceSteps: [
        { stepType: "TOOL_CALL", name: "getPaymentWalletAndTransactions", detail: "{}" },
        { stepType: "TOOL_CALL", name: "searchEnterprisePolicies", detail: "{}" }
      ],
      approvalRequests: [{ id: "demo", sessionId: "demo", toolName: "escalatePaymentRefund", toolDescription: "", arguments: {} }]
    };

    const plan = buildFlowPlanFromResponse(targetTrace);
    setFlowHops(idleHops());
    setFlowCaption("Replaying request execution step by step...");

    let stepDelay = 0;
    plan.hops.forEach((h) => {
      if (h.state === "skip") {
        const tid = window.setTimeout(() => {
          setFlowHops((prev) => prev.map((x) => (x.idx === h.idx ? h : x)));
        }, stepDelay);
        flowTimersRef.current.push(tid);
        return;
      }
      const tActive = window.setTimeout(() => {
        setFlowHops((prev) => prev.map((x) => (x.idx === h.idx ? { ...h, state: "active" } : x)));
        setFlowCaption(`Hop ${h.idx + 1}: ${h.desc}`);
      }, stepDelay);
      const tFinal = window.setTimeout(() => {
        setFlowHops((prev) => prev.map((x) => (x.idx === h.idx ? h : x)));
      }, stepDelay + 280);
      flowTimersRef.current.push(tActive, tFinal);
      stepDelay += 330;
    });
    const tEnd = window.setTimeout(() => setFlowCaption(plan.caption), stepDelay + 60);
    flowTimersRef.current.push(tEnd);
  }, [busy, clearFlowTimers, lastTraces, activeAgent, sessions]);

  const startBusyTimer = useCallback(() => {
    const start = Date.now();
    setThinkingSeconds("0.0s");
    if (thinkingTimerRef.current) window.clearInterval(thinkingTimerRef.current);
    thinkingTimerRef.current = window.setInterval(() => {
      setThinkingSeconds(((Date.now() - start) / 1000).toFixed(1) + "s");
    }, 120);
  }, []);

  const stopBusyTimer = useCallback(() => {
    if (thinkingTimerRef.current) {
      window.clearInterval(thinkingTimerRef.current);
      thinkingTimerRef.current = null;
    }
  }, []);

  const applyAgentResponse = useCallback(
    (data: ChatApiResponse, targetAgent: AgentId) => {
      clearFlowTimers();
      if (data.sessionId) {
        setSessions((prev) =>
          prev[targetAgent] === data.sessionId ? prev : { ...prev, [targetAgent]: data.sessionId }
        );
      }
      setLastTraces((prev) => ({ ...prev, [targetAgent]: data }));
      const plan = buildFlowPlanFromResponse(data);
      setFlowHops(plan.hops);
      setFlowCaption(plan.caption);

      let newItem: ChatItem;
      if (data.status === "BLOCKED") {
        newItem = {
          kind: "msg",
          id: makeId(),
          role: "blocked",
          text: data.reply || "Blocked by Choreo AI Gateway",
          meta: `Blocked in ${data.latencyMs ?? 1} ms · 0 LLM calls`,
          time: nowTimeLabel()
        };
      } else if (data.status === "AWAITING_APPROVAL") {
        newItem = {
          kind: "hitl",
          id: makeId(),
          requests: data.approvalRequests || [],
          resolved: false
        };
      } else if (data.status === "STALE_APPROVAL") {
        newItem = {
          kind: "msg",
          id: makeId(),
          role: "notice",
          text: data.reply || "That approval card expired. Send the prompt again to generate a fresh approval request.",
          time: nowTimeLabel()
        };
      } else if (data.status === "ERROR") {
        newItem = {
          kind: "msg",
          id: makeId(),
          role: "blocked",
          text: data.errorMessage || "Unexpected agent error",
          time: nowTimeLabel()
        };
      } else {
        newItem = {
          kind: "msg",
          id: makeId(),
          role: "agent",
          text: data.reply || "(empty reply)",
          meta: `${data.latencyMs ?? 0} ms · ${(data.traceSteps || []).length} trace step(s)`,
          time: nowTimeLabel()
        };
      }

      setHistories((prev) => ({
        ...prev,
        [targetAgent]: [...prev[targetAgent], newItem]
      }));
    },
    [clearFlowTimers]
  );

  const sendChatForAgent = useCallback(
    async (targetAgent: AgentId, msg: string): Promise<boolean> => {
      if (busy) return false;
      const userMsg: ChatItem = {
        kind: "msg",
        id: makeId(),
        role: "user",
        text: msg,
        time: nowTimeLabel()
      };
      setHistories((prev) => ({
        ...prev,
        [targetAgent]: [...prev[targetAgent], userMsg]
      }));
      setBusy(true);
      startBusyTimer();
      startLiveFlowAnimation(targetAgent, false);

      try {
        const resp = await fetch("/api/chat", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            agentId: targetAgent,
            sessionId: sessions[targetAgent],
            message: msg,
            guardrailsEnabled
          })
        });
        const data: ChatApiResponse = await resp.json();
        applyAgentResponse(data, targetAgent);
        return true;
      } catch (err) {
        clearFlowTimers();
        setHistories((prev) => ({
          ...prev,
          [targetAgent]: [
            ...prev[targetAgent],
            {
              kind: "msg",
              id: makeId(),
              role: "blocked",
              text: "Connection error (your message was restored in the input box): " + (err as Error).message,
              time: nowTimeLabel()
            }
          ]
        }));
        return false;
      } finally {
        stopBusyTimer();
        setBusy(false);
        refreshAudit();
        refreshStatus();
      }
    },
    [
      busy,
      sessions,
      guardrailsEnabled,
      startBusyTimer,
      stopBusyTimer,
      startLiveFlowAnimation,
      applyAgentResponse,
      clearFlowTimers,
      refreshAudit,
      refreshStatus
    ]
  );

  const decideHitl = useCallback(
    async (approvalId: string, outcome: "APPROVE" | "REJECT", reason: string) => {
      if (busy) return;
      const targetAgent = activeAgent;
      setHistories((prev) => ({
        ...prev,
        [targetAgent]: [
          ...prev[targetAgent].map((item) => (item.kind === "hitl" ? { ...item, resolved: true } : item)),
          {
            kind: "msg",
            id: makeId(),
            role: "user",
            text: `Human Decision: ${outcome}${reason ? " — " + reason : ""}`,
            time: nowTimeLabel()
          }
        ]
      }));

      setBusy(true);
      startBusyTimer();
      startLiveFlowAnimation(targetAgent, true);

      try {
        const resp = await fetch("/api/decision", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            agentId: targetAgent,
            sessionId: sessions[targetAgent],
            decisions: {
              [approvalId]: { outcome, ...(reason ? { reason } : {}) }
            }
          })
        });
        const data: ChatApiResponse = await resp.json();
        applyAgentResponse(data, targetAgent);
      } catch (err) {
        clearFlowTimers();
        setHistories((prev) => ({
          ...prev,
          [targetAgent]: [
            ...prev[targetAgent],
            {
              kind: "msg",
              id: makeId(),
              role: "blocked",
              text: "Decision submission failed: " + (err as Error).message,
              time: nowTimeLabel()
            }
          ]
        }));
      } finally {
        stopBusyTimer();
        setBusy(false);
        refreshAudit();
        refreshStatus();
      }
    },
    [
      busy,
      activeAgent,
      sessions,
      startBusyTimer,
      stopBusyTimer,
      startLiveFlowAnimation,
      applyAgentResponse,
      clearFlowTimers,
      refreshAudit,
      refreshStatus
    ]
  );

  const launchGuidedAgent = useCallback(
    (agentId: AgentId, prompt: string, guideTitle?: string, guideBody?: string) => {
      setActiveAgent(agentId);
      setGuide(guideTitle ? { title: guideTitle, body: guideBody || "" } : null);
      setView("agents");
      window.scrollTo({ top: 0, behavior: "smooth" });
      void sendChatForAgent(agentId, prompt);
    },
    [sendChatForAgent]
  );

  const jumpToDatabase = useCallback((ds: DatasetId, statusFilter = "") => {
    setDataset(ds);
    setDbStatusFilter(statusFilter);
    setView("database");
    window.scrollTo({ top: 0, behavior: "smooth" });
  }, []);

  return (
    <div className="min-h-screen flex flex-col">
      {/* Sticky Translucent Navigation */}
      <header className="sticky top-0 z-40 nav-glass">
        <div className="max-w-[1320px] mx-auto px-4 sm:px-8 py-3 flex items-center justify-between gap-4 flex-wrap">
          <a
            href="#showcase"
            onClick={(e) => {
              e.preventDefault();
              setView("showcase");
            }}
            aria-label="Choreo Labs Integrator 5.1 Home"
            className="flex items-center gap-3 no-underline shrink-0"
          >
            <img
              src={theme === "dark" ? "/assets/choreo-labs-white.svg" : "/assets/choreo-labs-navy.svg"}
              alt="Choreo Labs"
              className="h-6 w-auto block"
            />
            <span className="w-px h-5" style={{ background: "var(--separator-strong)" }} aria-hidden="true" />
            <span className="text-[13px] font-semibold whitespace-nowrap" style={{ color: "var(--ink-secondary)" }}>
              Integrator 5.1
            </span>
          </a>

          <nav
            className="inline-flex items-center gap-1 p-1 rounded-[14px] overflow-x-auto max-w-full"
            style={{ background: "var(--bg-secondary)" }}
            role="tablist"
            aria-label="Workspace Sections"
          >
            {NAV_TABS.map((t) => {
              const active = view === t.id;
              return (
                <button
                  key={t.id}
                  type="button"
                  role="tab"
                  aria-selected={active}
                  onClick={() => {
                    setView(t.id);
                    if (t.id === "governance") refreshAudit();
                    window.scrollTo({ top: 0, behavior: "smooth" });
                  }}
                  className="pressable min-h-[42px] px-3.5 sm:px-4 rounded-[10px] text-[14px] sm:text-[15px] cursor-pointer whitespace-nowrap"
                  style={{
                    background: active ? "var(--bg-surface)" : "transparent",
                    color: active ? "var(--ink-primary)" : "var(--ink-secondary)",
                    fontWeight: active ? 600 : 500,
                    boxShadow: active ? "var(--shadow-sm)" : "none"
                  }}
                >
                  {t.label}
                </button>
              );
            })}
          </nav>

          <div className="flex items-center gap-2 shrink-0">
            <label
              title="Toggle AI Gateway Prompt & Reply Guardrails"
              className="inline-flex items-center gap-2 min-h-[44px] px-3 rounded-full text-[13px] font-medium cursor-pointer select-none"
              style={{
                background: "var(--bg-surface)",
                color: "var(--ink-secondary)",
                boxShadow: "var(--shadow-sm)"
              }}
            >
              <input
                type="checkbox"
                checked={guardrailsEnabled}
                onChange={(e) => setGuardrailsEnabled(e.target.checked)}
                className="sr-only"
              />
              <span
                className="relative w-9 h-[22px] rounded-full transition-colors shrink-0"
                style={{ background: guardrailsEnabled ? "var(--ok)" : "var(--separator-strong)" }}
              >
                <span
                  className="absolute top-[2px] left-[2px] w-[18px] h-[18px] rounded-full bg-white shadow transition-transform"
                  style={{ transform: guardrailsEnabled ? "translateX(14px)" : "translateX(0)" }}
                />
              </span>
              <span>Guardrails</span>
            </label>

            <button
              type="button"
              onClick={() => setTheme((prev) => (prev === "dark" ? "light" : "dark"))}
              aria-label="Switch color theme"
              title="Toggle Light / Dark Theme"
              className="pressable w-11 h-11 rounded-full flex items-center justify-center cursor-pointer"
              style={{
                background: "var(--bg-surface)",
                color: "var(--ink-primary)",
                boxShadow: "var(--shadow-sm)"
              }}
            >
              {theme === "dark" ? <Sun className="w-5 h-5" /> : <Moon className="w-5 h-5" />}
            </button>
          </div>
        </div>
      </header>

      {/* Main Content Container */}
      <main className="flex-1 w-full max-w-[1320px] mx-auto px-4 sm:px-8 pt-7 pb-16">
        {view === "showcase" && (
          <ShowcaseView
            status={status}
            statusError={statusError}
            onRefreshStatus={refreshStatus}
            onLaunchGuidedAgent={launchGuidedAgent}
            onJumpToDatabase={jumpToDatabase}
            onOpenXmlShowcase={() => {
              setView("esb");
              setXmlTrigger((n) => n + 1);
            }}
            onSwitchView={(v) => setView(v)}
          />
        )}

        {view === "agents" && (
          <AgentsView
            activeAgent={activeAgent}
            sessionId={sessions[activeAgent]}
            history={histories[activeAgent]}
            lastTrace={lastTraces[activeAgent]}
            flowHops={flowHops}
            flowCaption={flowCaption}
            thinkingStage={thinkingStage}
            thinkingSeconds={thinkingSeconds}
            busy={busy}
            guide={guide}
            receipts={audit.receipts}
            onDismissGuide={() => setGuide(null)}
            onSelectAgent={(id) => {
              if (busy) return;
              setActiveAgent(id);
              setGuide(null);
            }}
            onNewSession={() => {
              if (busy) return;
              setSessions((prev) => ({ ...prev, [activeAgent]: newSid(activeAgent.slice(0, 3)) }));
              setHistories((prev) => ({ ...prev, [activeAgent]: [] }));
              setLastTraces((prev) => ({ ...prev, [activeAgent]: null }));
              setGuide(null);
            }}
            onSendChat={(text) => sendChatForAgent(activeAgent, text)}
            onDecideHitl={decideHitl}
            onReplayFlow={replayFlow}
            onOpenGovernance={() => {
              setView("governance");
              refreshAudit();
            }}
          />
        )}

        {view === "esb" && (
          <EsbMcpView
            mcpTools={status?.mcpTools || []}
            autoRunXmlTrigger={xmlTrigger}
            onDataMutated={() => {
              refreshStatus();
              refreshAudit();
            }}
          />
        )}

        {view === "database" && (
          <DatabaseView
            dataset={dataset}
            initialStatusFilter={dbStatusFilter}
            onSelectDataset={(ds) => {
              setDataset(ds);
              setDbStatusFilter("");
            }}
            onLaunchAgent={(ag, prompt) => launchGuidedAgent(ag, prompt)}
            onDataMutated={() => {
              refreshStatus();
              refreshAudit();
            }}
          />
        )}

        {view === "governance" && (
          <GovernanceView
            audit={audit}
            guardrailsEnabled={guardrailsEnabled}
            onRefreshAudit={refreshAudit}
          />
        )}
      </main>
    </div>
  );
}
