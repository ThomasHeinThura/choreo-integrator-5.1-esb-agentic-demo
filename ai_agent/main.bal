import ballerina/ai;
import ballerina/http;
import ballerina/io;
import ballerina/log;
import ballerina/time;
import ballerina/url;
import ballerina/uuid;
import ballerinax/metrics.logs as _;
import wso2/icp.runtime.bridge as _;

listener http:Listener apiListener = new (9090, timeout = 120);

type XmlBridgeRequest record {|
    string 'xml;
|};

type McpTestRequest record {|
    string toolName;
    map<json> arguments = {};
|};

isolated function nowMs() returns int => <int>((time:utcNow()[0] * 1000) + <int>(time:utcNow()[1] * 1000d));

isolated function encParam(string raw) returns string {
    string|url:Error e = url:encode(raw.trim(), "UTF-8");
    return e is string ? e : "";
}

isolated function qp(http:Request req, string key, string fallback = "") returns string {
    string? v = req.getQueryParamValue(key);
    return v is string ? v : fallback;
}

isolated function forwardHttpResponse(http:Response|http:ClientError res) returns http:Response {
    http:Response out = new;
    if res is http:ClientError {
        out.statusCode = 502;
        out.setJsonPayload({errorMessage: res.message()});
        return out;
    }
    out.statusCode = res.statusCode;
    json|http:ClientError j = res.getJsonPayload();
    if j is json {
        out.setJsonPayload(j);
    } else {
        string|http:ClientError txt = res.getTextPayload();
        out.setTextPayload(txt is string ? txt : "");
    }
    return out;
}

isolated function extractTraceSteps(ai:Trace trace) returns TraceStep[] {
    TraceStep[] steps = [];
    foreach ai:Iteration iter in trace.iterations {
        foreach (ai:ChatAssistantMessage|ai:ChatFunctionMessage|ai:Error) item in iter.output {
            if item is ai:ChatAssistantMessage {
                ai:FunctionCall[]? tcs = item.toolCalls;
                if tcs is ai:FunctionCall[] {
                    foreach ai:FunctionCall tc in tcs {
                        steps.push({
                            stepType: "TOOL_CALL",
                            name: tc.name,
                            detail: (tc.arguments ?: {}).toJsonString()
                        });
                    }
                }
            } else if item is ai:ChatFunctionMessage {
                string obs = item.content ?: "";
                string clipped = obs.length() > 300 ? obs.substring(0, 300) + "..." : obs;
                steps.push({
                    stepType: "TOOL_RESULT",
                    name: item.name,
                    detail: clipped
                });
            }
        }
    }
    return steps;
}

isolated function buildApprovalResponse(string agentId, string sessionId, ai:ApprovalRequiredError err,
        TraceStep[] traceSteps, GuardrailReport? guardrails, int latencyMs) returns ChatApiResponse {
    ai:ApprovalRequest[] reqs = err.detail().requests;
    ApprovalItem[] items = from ai:ApprovalRequest r in reqs
        select {
            id: r.id,
            sessionId: r.sessionId,
            toolName: r.toolName,
            toolDescription: r.toolDescription,
            arguments: r.arguments
        };
    string toolNames = string:'join(", ", ...from ApprovalItem i in items
                select i.toolName);
    recordAuditEvent(agentId, sessionId, "PAUSED_FOR_HUMAN_APPROVAL", string `Paused awaiting human decision for: ${toolNames}`);
    TraceStep[] allSteps = [
        ...traceSteps,
        {
            stepType: "HITL_GATE",
            name: toolNames,
            detail: "Choreo Labs Integrator 5.1 durable agent paused before executing ESB write action"
        }
    ];
    return {
        status: "AWAITING_APPROVAL",
        agentId: agentId,
        sessionId: sessionId,
        reply: string `Action paused for human-in-the-loop approval (${toolNames}). Review the proposed parameters and Approve or Reject below.`,
        approvalRequests: items,
        traceSteps: allSteps,
        guardrails: guardrails,
        latencyMs: latencyMs
    };
}

isolated function isModelConnectionOrPolicyError(ai:Trace|ai:Error outcome) returns boolean {
    if outcome is ai:ApprovalRequiredError {
        return false;
    }
    string errMsg = "";
    if outcome is ai:Error {
        errMsg = outcome.message().toLowerAscii();
    } else {
        ai:ChatAssistantMessage|ai:Error outMsg = outcome.output;
        if outMsg is ai:ApprovalRequiredError {
            return false;
        }
        if outMsg is ai:Error {
            errMsg = outMsg.message().toLowerAscii();
        } else {
            return false;
        }
    }
    return errMsg.includes("connecting to the model")
        || errMsg.includes("cyber_policy")
        || errMsg.includes("content_filter")
        || errMsg.includes("bad request");
}

isolated function handleAgentOutcome(string agentId, string sessionId, ai:Trace|ai:Error outcome, GuardrailReport? guardrails, int startMs) returns ChatApiResponse {
    int latencyMs = nowMs() - startMs;
    if latencyMs < 0 {
        latencyMs = 0;
    }

    if outcome is ai:ApprovalRequiredError {
        return buildApprovalResponse(agentId, sessionId, outcome, [], guardrails, latencyMs);
    }

    if outcome is ai:Error {
        log:printError("Agent execution error", 'error = outcome);
        recordAuditEvent(agentId, sessionId, "AGENT_ERROR", outcome.message());
        return {
            status: "ERROR",
            agentId: agentId,
            sessionId: sessionId,
            reply: (),
            guardrails: guardrails,
            latencyMs: latencyMs,
            errorMessage: outcome.message()
        };
    }

    TraceStep[] steps = extractTraceSteps(outcome);
    ai:ChatAssistantMessage|ai:Error outMsg = outcome.output;
    if outMsg is ai:ApprovalRequiredError {
        return buildApprovalResponse(agentId, sessionId, outMsg, steps, guardrails, latencyMs);
    }

    string rawReply = outMsg is ai:ChatAssistantMessage ? (outMsg.content ?: "") : outMsg.message();
    boolean grEnabled = guardrails is GuardrailReport ? guardrails.enabled : true;
    ReplyGuardrailResult replyRes = inspectAnswerDetailed(rawReply, grEnabled);
    string safeReply = replyRes.cleanedReply;

    GuardrailReport? mergedGr = guardrails;
    if guardrails is GuardrailReport {
        string[] combinedFlags = [...guardrails.flags, ...replyRes.replyFlags];
        mergedGr = {
            enabled: guardrails.enabled,
            blocked: guardrails.blocked,
            blockReason: guardrails.blockReason,
            piiRedacted: guardrails.piiRedacted,
            checksRun: guardrails.checksRun,
            sanitizedPrompt: guardrails.sanitizedPrompt,
            flags: combinedFlags,
            replyChecks: replyRes.replyChecks,
            replyFlagged: replyRes.flagged
        };
    } else {
        mergedGr = {
            enabled: true,
            blocked: false,
            blockReason: (),
            piiRedacted: [],
            checksRun: ["Human Decision Verified"],
            sanitizedPrompt: "",
            flags: replyRes.replyFlags,
            replyChecks: replyRes.replyChecks,
            replyFlagged: replyRes.flagged
        };
    }

    if replyRes.flagged {
        recordAuditEvent(agentId, sessionId, "REPLY_GUARDRAIL_FLAGGED", string `Reply guardrail flags: ${string:'join(", ", ...replyRes.replyFlags)}`);
    }
    recordAuditEvent(agentId, sessionId, "COMPLETED", string `Completed turn with ${steps.length()} trace step(s) in ${latencyMs}ms`);

    return {
        status: "COMPLETED",
        agentId: agentId,
        sessionId: sessionId,
        reply: safeReply,
        traceSteps: steps,
        guardrails: mergedGr,
        latencyMs: latencyMs
    };
}

@http:ServiceConfig {
    cors: {
        allowOrigins: ["*"],
        allowMethods: ["GET", "POST", "OPTIONS"],
        allowHeaders: ["Content-Type"]
    }
}
service / on apiListener {

    resource function get .() returns http:Response|error {
        string html = check io:fileReadString(string `${webDir}/index.html`);
        http:Response res = new;
        res.setTextPayload(html, "text/html; charset=utf-8");
        return res;
    }

    resource function get styles\.css() returns http:Response|error {
        string css = check io:fileReadString(string `${webDir}/styles.css`);
        http:Response res = new;
        res.setTextPayload(css, "text/css; charset=utf-8");
        return res;
    }

    resource function get app\.js() returns http:Response|error {
        string js = check io:fileReadString(string `${webDir}/app.js`);
        http:Response res = new;
        res.setTextPayload(js, "application/javascript; charset=utf-8");
        return res;
    }

    resource function get assets/choreo\-labs\-navy\.svg() returns http:Response|error {
        string svg = check io:fileReadString(string `${webDir}/assets/choreo-labs-navy.svg`);
        http:Response res = new;
        res.setTextPayload(svg, "image/svg+xml; charset=utf-8");
        return res;
    }

    resource function get assets/choreo\-labs\-white\.svg() returns http:Response|error {
        string svg = check io:fileReadString(string `${webDir}/assets/choreo-labs-white.svg`);
        http:Response res = new;
        res.setTextPayload(svg, "image/svg+xml; charset=utf-8");
        return res;
    }

    resource function get api/status() returns json {
        ai:ToolConfig[] mcpTools = enterpriseMcpToolKit.getTools();
        json[] toolInfos = from ai:ToolConfig t in mcpTools
            select {
                name: t.name,
                description: t.description
            };

        boolean esbHealthy = false;
        int esbLatencyMs = 0;
        int t0 = nowMs();
        http:Response|http:ClientError esbHealthResp = esbClient->get("/health");
        if esbHealthResp is http:Response && esbHealthResp.statusCode == 200 {
            esbHealthy = true;
            esbLatencyMs = nowMs() - t0;
            if esbLatencyMs < 1 {
                esbLatencyMs = 1;
            }
        }

        json dbStats = ();
        http:Response|http:ClientError statsResp = esbClient->get("/stats");
        if statsResp is http:Response && statsResp.statusCode == 200 {
            json|http:ClientError sJson = statsResp.getJsonPayload();
            if sJson is json {
                dbStats = sJson;
            }
        }

        return {
            brand: "Choreo Labs",
            runtime: "Choreo Labs · Integrator 5.1 (Ballerina 2201.14.2)",
            esbEngine: "Choreo Labs · ESB (MI 4.7.0)",
            esbHealthy: esbHealthy,
            esbLatencyMs: esbLatencyMs,
            esbBaseUrl: esbBaseUrl,
            llmConfigured: isLlmConfigured(),
            provider: resolvedProviderLabel(),
            model: modelDeploymentId,
            mcpServerUrl: mcpServerUrl,
            mcpToolsCount: toolInfos.length(),
            mcpTools: toolInfos,
            dbStats: dbStats,
            agents: [
                {id: "payments", name: "Payments Recovery Agent"},
                {id: "erp", name: "ERP Supply Chain Agent"},
                {id: "lending", name: "SME Credit Pre-Check Agent"},
                {id: "customer360", name: "Customer 360 Offer Agent"}
            ]
        };
    }

    resource function post internal/llm/v1/chat/completions(http:Request req) returns http:Response {
        http:Response res = new;
        if !isOpenAiCompatibleMode() {
            res.statusCode = 404;
            res.setJsonPayload({"error": "internal OpenAI relay disabled in Azure mode"});
            return res;
        }
        string|http:HeaderNotFoundError providedKey = req.getHeader("api-key");
        string expectedKey = modelApiKey.trim().length() > 0 ? modelApiKey : "not-configured-yet";
        if providedKey is error || providedKey != expectedKey {
            res.statusCode = 401;
            res.setJsonPayload({"error": "unauthorized internal relay request"});
            return res;
        }
        json|http:ClientError body = req.getJsonPayload();
        if body is http:ClientError {
            res.statusCode = 400;
            res.setJsonPayload({"error": body.message()});
            return res;
        }
        json forwardBody = body;
        if body is map<json> {
            map<json> cleaned = body.clone();
            if cleaned.hasKey("reasoning_effort") {
                _ = cleaned.remove("reasoning_effort");
            }
            forwardBody = cleaned;
        }
        http:Request outReq = new;
        outReq.setHeader("Authorization", string `Bearer ${modelApiKey}`);
        outReq.setHeader("x-litellm-trace-id", string `choreo-${uuid:createType4AsString()}`);
        if modelServiceUrl.toLowerAscii().includes("openrouter.ai") {
            outReq.setHeader("HTTP-Referer", "https://github.com/ThomasHeinThura/choreo-integrator-5.1-esb-agentic-demo");
            outReq.setHeader("X-Title", "Choreo Labs Integrator 5.1 Showcase");
        }
        outReq.setJsonPayload(forwardBody, "application/json");
        http:Response|http:ClientError upstream = upstreamLlmClient->post("/chat/completions", outReq);
        if upstream is http:ClientError {
            res.statusCode = 502;
            res.setJsonPayload({"error": {"message": upstream.message()}});
            return res;
        }
        res.statusCode = upstream.statusCode;
        json|http:ClientError upJson = upstream.getJsonPayload();
        if upJson is json {
            res.setJsonPayload(upJson);
        } else {
            string|http:ClientError upText = upstream.getTextPayload();
            res.setTextPayload(upText is string ? upText : "");
        }
        return res;
    }

    resource function post api/chat(@http:Payload ChatApiRequest req) returns ChatApiResponse|http:BadRequest {
        ai:Agent? selected = selectAgent(req.agentId);
        if selected is () {
            return <http:BadRequest>{body: {message: string `Unknown agentId: ${req.agentId}`}};
        }

        int startMs = nowMs();
        GuardrailReport gr = inspectPrompt(req.message, req.guardrailsEnabled);

        if gr.blocked {
            string flagLabel = gr.flags.length() > 0 ? string:'join(", ", ...gr.flags) : "GUARDRAIL_BLOCKED";
            recordAuditEvent(req.agentId, req.sessionId, "GUARDRAIL_BLOCKED", string `[${flagLabel}] ${gr.blockReason ?: "Blocked by Choreo AI Gateway"}`);
            return {
                status: "BLOCKED",
                agentId: req.agentId,
                sessionId: req.sessionId,
                reply: gr.blockReason,
                traceSteps: [
                    {
                        stepType: "AI_GATEWAY_BLOCK",
                        name: flagLabel,
                        detail: gr.blockReason ?: "Blocked"
                    }
                ],
                guardrails: gr,
                latencyMs: 1
            };
        }

        if !isLlmConfigured() {
            return {
                status: "ERROR",
                agentId: req.agentId,
                sessionId: req.sessionId,
                reply: (),
                guardrails: gr,
                latencyMs: 1,
                errorMessage: "LLM API key is not configured. Run scripts/sync-env.sh or set MODEL_API_KEY in .env."
            };
        }

        string activeSessionId = req.sessionId;
        ai:Trace|ai:Error outcome = selected.run(gr.sanitizedPrompt, sessionId = activeSessionId);

        if isModelConnectionOrPolicyError(outcome) {
            string freshSessionId = req.agentId.substring(0, 3) + "-" + uuid:createRandomUuid().substring(0, 6);
            log:printWarn("Model policy/connection error detected; retrying on clean session", oldSession = activeSessionId, newSession = freshSessionId);
            recordAuditEvent(req.agentId, freshSessionId, "SESSION_AUTO_RECOVERED", string `Rotated session from ${activeSessionId} after upstream model safety/policy filter`);
            ai:Trace|ai:Error retryOutcome = selected.run(gr.sanitizedPrompt, sessionId = freshSessionId);
            if isModelConnectionOrPolicyError(retryOutcome) {
                int latencyMs = nowMs() - startMs;
                if latencyMs < 1 {
                    latencyMs = 1;
                }
                recordAuditEvent(req.agentId, freshSessionId, "UPSTREAM_POLICY_BLOCK", "Upstream LLM safety/cybersecurity filter rejected prompt; clean session preserved");
                return {
                    status: "BLOCKED",
                    agentId: req.agentId,
                    sessionId: freshSessionId,
                    reply: "Blocked by upstream model safety policy (cybersecurity or content filter). Your session has been automatically reset — please continue with an enterprise Payments, ERP, Lending, or Customer 360 request.",
                    traceSteps: [
                        {
                            stepType: "AI_GATEWAY_BLOCK",
                            name: "Upstream Model Safety Filter",
                            detail: "Upstream Azure Foundry safety policy rejected the prompt. Session rotated cleanly so subsequent messages continue normally."
                        }
                    ],
                    guardrails: gr,
                    latencyMs: latencyMs
                };
            }
            return handleAgentOutcome(req.agentId, freshSessionId, retryOutcome, gr, startMs);
        }

        return handleAgentOutcome(req.agentId, activeSessionId, outcome, gr, startMs);
    }

    resource function post api/decision(@http:Payload DecisionApiRequest req) returns ChatApiResponse|http:BadRequest {
        ai:Agent? selected = selectAgent(req.agentId);
        if selected is () {
            return <http:BadRequest>{body: {message: string `Unknown agentId: ${req.agentId}`}};
        }

        int startMs = nowMs();
        map<ai:HumanDecision> decisionMap = {};
        foreach [string, DecisionItemInput] [approvalId, d] in req.decisions.entries() {
            ai:ApprovalOutcome outcomeEnum = d.outcome == "APPROVE" ? ai:APPROVE : ai:REJECT;
            string? reasonVal = d?.reason;
            if reasonVal is string && reasonVal.trim().length() > 0 {
                decisionMap[approvalId] = {outcome: outcomeEnum, reason: reasonVal};
            } else {
                decisionMap[approvalId] = {outcome: outcomeEnum};
            }
        }

        ai:Resume resumeInput = {decisions: decisionMap.cloneReadOnly()};
        ai:Trace|ai:Error outcome = selected.run(resumeInput, sessionId = req.sessionId);
        if outcome is ai:Error && outcome.message().toLowerAscii().includes("no pending approval") {
            int latencyMs = nowMs() - startMs;
            if latencyMs < 0 {
                latencyMs = 0;
            }
            recordAuditEvent(req.agentId, req.sessionId, "STALE_APPROVAL", "Approval card expired or already resolved");
            return {
                status: "STALE_APPROVAL",
                agentId: req.agentId,
                sessionId: req.sessionId,
                reply: "This approval request is no longer active (it was already resolved or the runtime restarted). Send the prompt again to generate a fresh approval card.",
                traceSteps: [],
                latencyMs: latencyMs
            };
        }
        return handleAgentOutcome(req.agentId, req.sessionId, outcome, (), startMs);
    }

    resource function post api/analyze\-feedback(@http:Payload FeedbackRequest req) returns FeedbackApiResponse {
        int startMs = nowMs();
        GuardrailReport gr = inspectPrompt(req.text, req.guardrailsEnabled);
        if gr.blocked {
            recordAuditEvent("feedback", "typed-api", "GUARDRAIL_BLOCKED", gr.blockReason ?: "Blocked by Choreo AI Gateway");
            return {analysis: (), guardrails: gr, latencyMs: 1, errorMessage: gr.blockReason};
        }
        if !isLlmConfigured() {
            return {analysis: (), guardrails: gr, latencyMs: 1, errorMessage: "LLM API key is not configured. Set MODEL_API_KEY in .env."};
        }

        FeedbackAnalysis|ai:Error res = modelProvider->generate(
            `Classify this enterprise customer feedback across Payments, ERP Supply Chain, Lending, Insurance, or Retail Operations. Return strictly typed sentiment (POSITIVE, NEGATIVE, or NEUTRAL), confidence (0.0 to 1.0), businessUnit, urgency (LOW, MEDIUM, or HIGH), summary, and recommendedAction.

Feedback: ${gr.sanitizedPrompt}`
        );
        int latencyMs = nowMs() - startMs;
        if latencyMs < 0 {
            latencyMs = 0;
        }
        if res is ai:Error {
            log:printError("Typed feedback generation error", 'error = res);
            return {analysis: (), guardrails: gr, latencyMs: latencyMs, errorMessage: res.message()};
        }
        recordAuditEvent("feedback", "typed-api", "TYPED_GENERATE", string `${res.businessUnit}: ${res.sentiment} (${res.urgency})`);
        return {analysis: res, guardrails: gr, latencyMs: latencyMs};
    }

    resource function get api/audit() returns json {
        return getAuditSnapshot();
    }

    resource function get api/demo/stats() returns http:Response {
        http:Response|http:ClientError res = esbClient->get("/stats");
        return forwardHttpResponse(res);
    }

    resource function get api/demo/customers(http:Request req) returns http:Response {
        string page = qp(req, "page", "1");
        string lim = qp(req, "limit", "25");
        string search = encParam(qp(req, "search"));
        string city = encParam(qp(req, "city"));
        string seg = encParam(qp(req, "segment"));
        http:Response|http:ClientError res = backendClient->get(string `/api/customers?page=${page}&limit=${lim}&search=${search}&city=${city}&segment=${seg}`);
        return forwardHttpResponse(res);
    }

    resource function get api/demo/payments(http:Request req) returns http:Response {
        string page = qp(req, "page", "1");
        string lim = qp(req, "limit", "25");
        string status = encParam(qp(req, "status"));
        string search = encParam(qp(req, "search"));
        http:Response|http:ClientError res = backendClient->get(string `/api/payments/transactions?page=${page}&limit=${lim}&status=${status}&search=${search}`);
        return forwardHttpResponse(res);
    }

    resource function post api/demo/payments(@http:Payload json body) returns http:Response {
        recordAuditEvent("demo", "ui-sim", "PAYMENT_SIMULATED", "Simulated payment transaction injected via console");
        http:Response|http:ClientError res = backendClient->post("/api/payments/transactions", body);
        return forwardHttpResponse(res);
    }

    resource function get api/demo/erp/inventory(http:Request req) returns http:Response {
        string page = qp(req, "page", "1");
        string lim = qp(req, "limit", "25");
        string status = encParam(qp(req, "status"));
        string search = encParam(qp(req, "search"));
        http:Response|http:ClientError res = backendClient->get(string `/api/erp/inventory?page=${page}&limit=${lim}&status=${status}&search=${search}`);
        return forwardHttpResponse(res);
    }

    resource function get api/demo/erp/orders(http:Request req) returns http:Response {
        string page = qp(req, "page", "1");
        string lim = qp(req, "limit", "25");
        string status = encParam(qp(req, "status"));
        string search = encParam(qp(req, "search"));
        http:Response|http:ClientError res = backendClient->get(string `/api/erp/orders?page=${page}&limit=${lim}&status=${status}&search=${search}`);
        return forwardHttpResponse(res);
    }

    resource function get api/demo/loans(http:Request req) returns http:Response {
        string page = qp(req, "page", "1");
        string lim = qp(req, "limit", "25");
        string status = encParam(qp(req, "status"));
        string search = encParam(qp(req, "search"));
        http:Response|http:ClientError res = backendClient->get(string `/api/banking/loans?page=${page}&limit=${lim}&status=${status}&search=${search}`);
        return forwardHttpResponse(res);
    }

    resource function get api/demo/policies(http:Request req) returns http:Response {
        string page = qp(req, "page", "1");
        string lim = qp(req, "limit", "25");
        string status = encParam(qp(req, "status"));
        string search = encParam(qp(req, "search"));
        http:Response|http:ClientError res = backendClient->get(string `/api/insurance/policies?page=${page}&limit=${lim}&status=${status}&search=${search}`);
        return forwardHttpResponse(res);
    }

    resource function post api/esb/xml\-bridge(@http:Payload XmlBridgeRequest req) returns json {
        int t0 = nowMs();
        http:Request outReq = new;
        outReq.setTextPayload(req.'xml, "application/xml");
        http:Response|http:ClientError resp = esbXmlClient->post("/purchase-order", outReq);
        int latencyMs = nowMs() - t0;
        if latencyMs < 1 {
            latencyMs = 1;
        }
        if resp is http:ClientError {
            return {ok: false, latencyMs: latencyMs, errorMessage: resp.message()};
        }
        string|http:HeaderNotFoundError eng = resp.getHeader("X-ESB-Engine");
        string|http:HeaderNotFoundError xform = resp.getHeader("X-ESB-Transform");
        string|http:HeaderNotFoundError rt = resp.getHeader("X-ESB-Route");
        json|http:ClientError body = resp.getJsonPayload();
        string rawBody = body is json ? "" : ((resp.getTextPayload() is string) ? <string>(checkpanic resp.getTextPayload()) : "");
        recordAuditEvent("esb", "xml-bridge", "ESB_XML_TO_JSON", string `Choreo Labs ESB XML->JSON mediation completed in ${latencyMs}ms`);
        return {
            ok: resp.statusCode < 400,
            statusCode: resp.statusCode,
            latencyMs: latencyMs,
            esbEngine: eng is string ? eng : "Choreo-Labs-ESB-MI-4.7.0",
            esbTransform: xform is string ? xform : "XML-to-JSON-Synapse",
            esbRoute: rt is string ? rt : "erp-xml-bridge",
            responseBody: body is json ? body : {raw: rawBody}
        };
    }

    resource function post api/esb/reconcile(@http:Payload json body) returns json {
        int t0 = nowMs();
        http:Response|http:ClientError resp = esbClient->post("/erp/reconcile", body);
        int latencyMs = nowMs() - t0;
        if latencyMs < 1 {
            latencyMs = 1;
        }
        if resp is http:ClientError {
            return {ok: false, latencyMs: latencyMs, errorMessage: resp.message()};
        }
        string|http:HeaderNotFoundError eng = resp.getHeader("X-ESB-Engine");
        string|http:HeaderNotFoundError rt = resp.getHeader("X-ESB-Route");
        json|http:ClientError resBody = resp.getJsonPayload();
        recordAuditEvent("esb", "reconcile", "ESB_RECONCILE", string `Payment-ERP reconciliation mediated by Choreo Labs ESB (${latencyMs}ms)`);
        return {
            ok: resp.statusCode < 400,
            statusCode: resp.statusCode,
            latencyMs: latencyMs,
            esbEngine: eng is string ? eng : "Choreo-Labs-ESB-MI-4.7.0",
            esbRoute: rt is string ? rt : "payment-erp-reconcile",
            responseBody: resBody is json ? resBody : ()
        };
    }

    resource function get api/esb/routes() returns json {
        boolean healthy = false;
        int latencyMs = 0;
        json healthBody = ();
        int t0 = nowMs();
        http:Response|http:ClientError resp = esbClient->get("/health");
        if resp is http:Response && resp.statusCode == 200 {
            healthy = true;
            latencyMs = nowMs() - t0;
            if latencyMs < 1 {
                latencyMs = 1;
            }
            json|http:ClientError jb = resp.getJsonPayload();
            if jb is json {
                healthBody = jb;
            }
        }
        return {
            engine: "Choreo Labs · Integrator ESB (MI 4.7.0)",
            healthy: healthy,
            latencyMs: latencyMs,
            health: healthBody,
            routes: [
                {method: "GET", path: "/esb/v1/health", mediation: "Synapse PayloadFactory", target: "In-Memory ESB Health Probe"},
                {method: "GET", path: "/esb/v1/stats", mediation: "REST Pass-Through + Headers", target: "core-backend:8080/api/stats"},
                {method: "GET", path: "/esb/v1/customers/search", mediation: "Query Extract + Default Fallback", target: "core-backend:8080/api/customers"},
                {method: "GET", path: "/esb/v1/customers/{id}/summary", mediation: "URI-Template Routing", target: "Customer 360 Summary API"},
                {method: "GET", path: "/esb/v1/payments/customers/{id}", mediation: "URI-Template Routing", target: "Payments Ledger Profile API"},
                {method: "GET", path: "/esb/v1/payments/flagged", mediation: "Query Extract + Queue Filter", target: "Payments Flagged Queue API"},
                {method: "POST", path: "/esb/v1/payments/refunds", mediation: "JSON Mediation + Fault Handler", target: "Payments Priority Reversal Queue"},
                {method: "GET", path: "/esb/v1/erp/inventory/alerts", mediation: "REST Pass-Through", target: "ERP Inventory Alerts API"},
                {method: "GET", path: "/esb/v1/erp/orders", mediation: "Query Extract + Filter", target: "ERP Purchase Orders API"},
                {method: "POST", path: "/esb/v1/erp/purchase-orders", mediation: "JSON Mediation (HITL Write)", target: "ERP PO Creation API"},
                {method: "POST", path: "/esb/v1/erp/reconcile", mediation: "Cross-System Payment-ERP Sync", target: "Payment <-> ERP Reconciliation"},
                {method: "GET", path: "/esb/v1/banking/customers/{id}", mediation: "URI-Template Routing", target: "Core Lending Profile API"},
                {method: "POST", path: "/esb/v1/banking/loans/pre-approve", mediation: "JSON Mediation (HITL Write)", target: "SME Credit Underwriting Queue"},
                {method: "GET", path: "/esb/v1/insurance/customers/{id}", mediation: "URI-Template Routing", target: "Insurance Policies API"},
                {method: "POST", path: "/esb/v1/insurance/offers", mediation: "JSON Mediation (HITL Write)", target: "Customer Offer API"},
                {method: "GET", path: "/esb/v1/retail/customers/{id}", mediation: "URI-Template Routing", target: "Retail Loyalty API"},
                {method: "POST", path: "/esb/xml/purchase-order", mediation: "XPath Extract + XML->JSON PayloadFactory", target: "Legacy ERP XML Bridge"}
            ]
        };
    }

    resource function post api/mcp/test\-tool(@http:Payload McpTestRequest req) returns json {
        int t0 = nowMs();
        json rpcPayload = {
            jsonrpc: "2.0",
            id: 101,
            method: "tools/call",
            params: {
                name: req.toolName,
                arguments: req.arguments
            }
        };
        http:Request outReq = new;
        outReq.setJsonPayload(rpcPayload);
        outReq.setHeader("Accept", "application/json, text/event-stream");
        http:Response|http:ClientError resp = mcpHttpClient->post("", outReq);
        int latencyMs = nowMs() - t0;
        if latencyMs < 1 {
            latencyMs = 1;
        }
        if resp is http:ClientError {
            return {ok: false, toolName: req.toolName, latencyMs: latencyMs, errorMessage: resp.message()};
        }
        string|http:ClientError txt = resp.getTextPayload();
        string raw = txt is string ? txt : "";
        string jsonText = raw;
        if raw.includes("data:") {
            string[] lines = re `\r?\n`.split(raw);
            foreach string ln in lines {
                if ln.startsWith("data:") {
                    jsonText = ln.substring(5).trim();
                }
            }
        }
        json|error parsed = jsonText.fromJsonString();
        return {
            ok: resp.statusCode < 400,
            statusCode: resp.statusCode,
            toolName: req.toolName,
            latencyMs: latencyMs,
            result: parsed is json ? parsed : {raw: raw}
        };
    }
}
