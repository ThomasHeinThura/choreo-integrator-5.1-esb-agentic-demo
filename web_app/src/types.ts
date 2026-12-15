export type ViewId = "showcase" | "agents" | "esb" | "database" | "governance";
export type AgentId = "payments" | "erp" | "lending" | "customer360";
export type DatasetId = "customers" | "payments" | "inventory" | "orders" | "loans" | "policies";
export type ThemeMode = "light" | "dark";

export interface McpToolInfo {
  name: string;
  description: string;
}

export interface DbStats {
  total_records: number;
  counts?: Record<string, number>;
  anomalies?: Record<string, number>;
}

export interface StatusResponse {
  brand: string;
  runtime: string;
  esbEngine: string;
  esbHealthy: boolean;
  esbLatencyMs: number;
  esbBaseUrl: string;
  llmConfigured: boolean;
  provider: string;
  model: string;
  mcpServerUrl: string;
  mcpToolsCount: number;
  mcpTools: McpToolInfo[];
  dbStats: DbStats | null;
}

export interface GuardrailReport {
  enabled: boolean;
  blocked: boolean;
  blockReason?: string | null;
  piiRedacted?: string[];
  checksRun?: string[];
  sanitizedPrompt?: string;
  flags?: string[];
  replyChecks?: string[];
  replyFlagged?: boolean;
}

export interface TraceStep {
  stepType: string;
  name: string;
  detail: string;
}

export interface ApprovalItem {
  id: string;
  sessionId: string;
  toolName: string;
  toolDescription: string;
  arguments: Record<string, unknown>;
}

export interface ChatApiResponse {
  status: "COMPLETED" | "AWAITING_APPROVAL" | "BLOCKED" | "STALE_APPROVAL" | "ERROR" | string;
  agentId: string;
  sessionId: string;
  reply?: string | null;
  approvalRequests?: ApprovalItem[];
  traceSteps?: TraceStep[];
  guardrails?: GuardrailReport | null;
  latencyMs?: number;
  errorMessage?: string | null;
}

export type ChatItem =
  | {
      kind: "msg";
      id: string;
      role: "user" | "agent" | "blocked" | "notice";
      text: string;
      meta?: string;
      time?: string;
    }
  | {
      kind: "hitl";
      id: string;
      requests: ApprovalItem[];
      resolved: boolean;
    };

export interface ActionReceipt {
  receiptId: string;
  timestamp: string;
  actionType: string;
  customerId: string;
  status: string;
  summary: string;
  details: Record<string, unknown>;
}

export interface AuditEvent {
  eventId: string;
  timestamp: string;
  agentId: string;
  sessionId: string;
  eventType: string;
  summary: string;
}

export interface AuditResponse {
  receipts: ActionReceipt[];
  events: AuditEvent[];
}

export interface EsbRouteItem {
  method: string;
  path: string;
  mediation: string;
  target: string;
}

export interface EsbRoutesResponse {
  engine: string;
  healthy: boolean;
  latencyMs: number;
  routes: EsbRouteItem[];
}

export interface FeedbackAnalysis {
  sentiment: "POSITIVE" | "NEGATIVE" | "NEUTRAL";
  confidence: number;
  businessUnit: string;
  urgency: "LOW" | "MEDIUM" | "HIGH";
  summary: string;
  recommendedAction: string;
}

export interface FeedbackApiResponse {
  analysis: FeedbackAnalysis | null;
  guardrails?: GuardrailReport;
  latencyMs?: number;
  errorMessage?: string | null;
}

export type FlowNodeMode = "idle" | "active" | "done" | "warn" | "block" | "skip";

export interface FlowHopState {
  idx: number;
  state: FlowNodeMode;
  desc: string;
}

export interface FlowPlan {
  caption: string;
  hops: FlowHopState[];
}
