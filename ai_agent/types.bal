public type Sentiment "POSITIVE"|"NEGATIVE"|"NEUTRAL";
public type Urgency "LOW"|"MEDIUM"|"HIGH";

public type FeedbackAnalysis record {|
    Sentiment sentiment;
    decimal confidence;
    string businessUnit;
    Urgency urgency;
    string summary;
    string recommendedAction;
|};

public type GuardrailReport record {|
    boolean enabled;
    boolean blocked;
    string? blockReason;
    string[] piiRedacted;
    string[] checksRun;
    string sanitizedPrompt;
    string[] flags = [];
    string[] replyChecks = [];
    boolean replyFlagged = false;
|};

public type ReplyGuardrailResult record {|
    string cleanedReply;
    string[] replyChecks;
    string[] replyFlags;
    boolean flagged;
|};

public type TraceStep record {|
    string stepType;
    string name;
    string detail;
|};

public type ApprovalItem record {|
    string id;
    string sessionId;
    string toolName;
    string toolDescription;
    map<json> arguments;
|};

public type ChatApiRequest record {|
    string agentId;
    string sessionId;
    string message;
    boolean guardrailsEnabled = true;
|};

public type DecisionItemInput record {|
    "APPROVE"|"REJECT" outcome;
    string reason?;
|};

public type DecisionApiRequest record {|
    string agentId;
    string sessionId;
    map<DecisionItemInput> decisions;
|};

public type ChatApiResponse record {|
    string status;
    string agentId;
    string sessionId;
    string? reply;
    ApprovalItem[] approvalRequests = [];
    TraceStep[] traceSteps = [];
    GuardrailReport? guardrails = ();
    int latencyMs;
    string? errorMessage = ();
|};

public type FeedbackRequest record {|
    string text;
    boolean guardrailsEnabled = true;
|};

public type FeedbackApiResponse record {|
    FeedbackAnalysis? analysis;
    GuardrailReport guardrails;
    int latencyMs;
    string? errorMessage = ();
|};

public type ActionReceipt record {|
    string receiptId;
    string timestamp;
    string actionType;
    string customerId;
    string status;
    string summary;
    map<json> details;
|};

public type AuditEvent record {|
    string eventId;
    string timestamp;
    string agentId;
    string sessionId;
    string eventType;
    string summary;
|};
