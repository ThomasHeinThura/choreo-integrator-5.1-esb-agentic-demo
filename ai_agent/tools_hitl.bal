import ballerina/ai;
import ballerina/http;
import ballerina/log;
import ballerina/time;
import ballerina/uuid;

isolated ActionReceipt[] committedReceipts = [];
isolated AuditEvent[] auditLog = [];

isolated function nowIso() returns string => time:utcToString(time:utcNow());

public isolated function recordAuditEvent(string agentId, string sessionId, string eventType, string summary) {
    AuditEvent ev = {
        eventId: "AUD-" + uuid:createRandomUuid().substring(0, 8).toUpperAscii(),
        timestamp: nowIso(),
        agentId: agentId,
        sessionId: sessionId,
        eventType: eventType,
        summary: summary
    };
    lock {
        auditLog.push(ev.cloneReadOnly());
        if auditLog.length() > 150 {
            _ = auditLog.shift();
        }
    }
    http:Response|http:ClientError dbRes = backendClient->post("/api/audit/event", ev.toJson());
    if dbRes is http:ClientError {
        log:printDebug("Audit event DB sync skipped", reason = dbRes.message());
    }
}

isolated function recordActionReceipt(string actionType, string customerId, string summary, map<json> details,
        string status = "EXECUTED_AFTER_HUMAN_APPROVAL") returns ActionReceipt {
    ActionReceipt receipt = {
        receiptId: "RCPT-" + uuid:createRandomUuid().substring(0, 8).toUpperAscii(),
        timestamp: nowIso(),
        actionType: actionType,
        customerId: customerId,
        status: status,
        summary: summary,
        details: details.cloneReadOnly()
    };
    lock {
        committedReceipts.push(receipt.cloneReadOnly());
        if committedReceipts.length() > 60 {
            _ = committedReceipts.shift();
        }
    }
    http:Response|http:ClientError dbRes = backendClient->post("/api/audit/receipt", receipt.toJson());
    if dbRes is http:ClientError {
        log:printDebug("Audit receipt DB sync skipped", reason = dbRes.message());
    }
    return receipt;
}

public isolated function getAuditSnapshot() returns json {
    http:Response|http:ClientError dbResp = backendClient->get("/api/audit");
    if dbResp is http:Response && dbResp.statusCode == 200 {
        json|http:ClientError dbJson = dbResp.getJsonPayload();
        if dbJson is json {
            return dbJson;
        }
    }
    ActionReceipt[] r;
    AuditEvent[] e;
    lock {
        r = committedReceipts.reverse().cloneReadOnly();
    }
    lock {
        e = auditLog.reverse().cloneReadOnly();
    }
    return {receipts: r, events: e};
}

isolated function postViaEsb(string path, json payload) returns record {| json body; string esbEngine; string esbRoute; |}|error {
    http:Response|http:ClientError resp = esbClient->post(path, payload);
    if resp is http:ClientError {
        return error(string `Choreo Labs ESB call failed for ${path}: ${resp.message()}`);
    }
    string|http:HeaderNotFoundError engHdr = resp.getHeader("X-ESB-Engine");
    string|http:HeaderNotFoundError routeHdr = resp.getHeader("X-ESB-Route");
    string esbEngine = engHdr is string ? engHdr : "Choreo-Labs-ESB-MI-4.7.0";
    string esbRoute = routeHdr is string ? routeHdr : path;
    json|http:ClientError body = resp.getJsonPayload();
    if body is http:ClientError {
        return error(string `Invalid JSON from ESB (${resp.statusCode}) on ${path}`);
    }
    if resp.statusCode >= 400 {
        return error(string `ESB backend returned HTTP ${resp.statusCode}: ${body.toJsonString()}`);
    }
    return {body: body, esbEngine: esbEngine, esbRoute: esbRoute};
}

@ai:AgentTool {
    description: "Escalate and execute a payment refund or stuck-transfer reversal ticket via Choreo Labs ESB into PostgreSQL. Requires Payments Supervisor human approval before execution.",
    requiresApproval: true
}
public isolated function escalatePaymentRefund(string customerId, string transactionId, decimal amountUsd, string reason) returns ActionReceipt {
    log:printInfo("Executing APPROVED payment refund via ESB", customerId = customerId, transactionId = transactionId, amountUsd = amountUsd);
    json reqBody = {
        customerId: customerId,
        transactionId: transactionId,
        amountUsd: amountUsd,
        reason: reason,
        approvedBy: "Payments Supervisor"
    };
    var esbRes = postViaEsb("/payments/refunds", reqBody);
    if esbRes is error {
        recordAuditEvent("payments", "hitl", "ACTION_FAILED", string `Payment refund ${transactionId} ESB error: ${esbRes.message()}`);
        return recordActionReceipt("PAYMENT_REFUND_ESCALATION", customerId, string `ESB error for ${transactionId}: ${esbRes.message()}`, {errorMessage: esbRes.message()}, "FAILED_AT_ESB");
    }
    map<json> details = {
        transactionId: transactionId,
        amountUsd: amountUsd,
        reason: reason,
        esbEngine: esbRes.esbEngine,
        esbRoute: esbRes.esbRoute,
        backendRecord: esbRes.body
    };
    ActionReceipt receipt = recordActionReceipt(
        "PAYMENT_REFUND_ESCALATION",
        customerId,
        string `Refund/reversal executed via ESB for ${transactionId} ($${amountUsd})`,
        details
    );
    recordAuditEvent("payments", "hitl", "ACTION_EXECUTED", string `${receipt.receiptId}: Refund ${transactionId} persisted via ESB (${esbRes.esbRoute})`);
    return receipt;
}

@ai:AgentTool {
    description: "Create a replenishment ERP Purchase Order via Choreo Labs ESB into PostgreSQL for critical or low-stock alerts. Requires Supply Planner human approval before execution.",
    requiresApproval: true
}
public isolated function createErpPurchaseOrder(string customerId, string supplier, string storeLocation, string sku, int quantity, string rationale) returns ActionReceipt {
    log:printInfo("Executing APPROVED ERP Purchase Order via ESB", customerId = customerId, sku = sku, quantity = quantity, store = storeLocation);
    json reqBody = {
        customerId: customerId,
        supplier: supplier,
        storeLocation: storeLocation,
        sku: sku,
        quantity: quantity,
        requestedBy: "Integrator 5.1 ERP Agent",
        sourceChannel: "AGENT_HITL_ESB",
        rationale: rationale
    };
    var esbRes = postViaEsb("/erp/purchase-orders", reqBody);
    if esbRes is error {
        recordAuditEvent("erp", "hitl", "ACTION_FAILED", string `ERP PO creation failed: ${esbRes.message()}`);
        return recordActionReceipt("ERP_PURCHASE_ORDER", customerId, string `ESB error creating PO for ${sku}: ${esbRes.message()}`, {errorMessage: esbRes.message()}, "FAILED_AT_ESB");
    }
    string poNum = "PO-CREATED";
    if esbRes.body is map<json> {
        json p = (<map<json>>esbRes.body)["poNumber"];
        if p is string {
            poNum = p;
        }
    }
    map<json> details = {
        poNumber: poNum,
        sku: sku,
        quantity: quantity,
        storeLocation: storeLocation,
        supplier: supplier,
        rationale: rationale,
        esbEngine: esbRes.esbEngine,
        esbRoute: esbRes.esbRoute,
        backendRecord: esbRes.body
    };
    ActionReceipt receipt = recordActionReceipt(
        "ERP_PURCHASE_ORDER",
        customerId,
        string `ERP PO ${poNum} (${quantity}x ${sku} -> ${storeLocation}) persisted via ESB`,
        details
    );
    recordAuditEvent("erp", "hitl", "ACTION_EXECUTED", string `${receipt.receiptId}: Created ${poNum} via ESB (${esbRes.esbRoute})`);
    return receipt;
}

@ai:AgentTool {
    description: "Reconcile a payment transaction with an unpaid ERP Purchase Order across Choreo Labs ESB, unlocking warehouse dispatch. Requires Finance/Planner human approval before execution.",
    requiresApproval: true
}
public isolated function reconcilePaymentWithErp(string customerId, string transactionId, string poNumber, string note) returns ActionReceipt {
    log:printInfo("Executing APPROVED Payment-ERP reconciliation via ESB", customerId = customerId, transactionId = transactionId, poNumber = poNumber);
    json reqBody = {
        customerId: customerId,
        transactionId: transactionId,
        poNumber: poNumber,
        note: note
    };
    var esbRes = postViaEsb("/erp/reconcile", reqBody);
    if esbRes is error {
        recordAuditEvent("erp", "hitl", "ACTION_FAILED", string `Reconcile ${transactionId} <-> ${poNumber} failed: ${esbRes.message()}`);
        return recordActionReceipt("PAYMENT_ERP_RECONCILE", customerId, string `ESB error reconciling ${transactionId} & ${poNumber}: ${esbRes.message()}`, {errorMessage: esbRes.message()}, "FAILED_AT_ESB");
    }
    map<json> details = {
        transactionId: transactionId,
        poNumber: poNumber,
        note: note,
        esbEngine: esbRes.esbEngine,
        esbRoute: esbRes.esbRoute,
        backendRecord: esbRes.body
    };
    ActionReceipt receipt = recordActionReceipt(
        "PAYMENT_ERP_RECONCILE",
        customerId,
        string `Reconciled payment ${transactionId} with ERP ${poNumber} via ESB`,
        details
    );
    recordAuditEvent("erp", "hitl", "ACTION_EXECUTED", string `${receipt.receiptId}: Reconciled ${transactionId} <-> ${poNumber} via ESB`);
    return receipt;
}

@ai:AgentTool {
    description: "Submit an SME Loan pre-approval recommendation pack to the core lending underwriting queue via Choreo Labs ESB. Requires Loan Officer human approval before execution.",
    requiresApproval: true
}
public isolated function submitLoanPreApproval(string customerId, string applicationId, decimal recommendedLimitUsd, string riskTier, string rationale) returns ActionReceipt {
    log:printInfo("Executing APPROVED SME Loan pre-approval via ESB", customerId = customerId, applicationId = applicationId, recommendedLimitUsd = recommendedLimitUsd);
    json reqBody = {
        customerId: customerId,
        applicationId: applicationId,
        recommendedLimitUsd: recommendedLimitUsd,
        riskTier: riskTier,
        rationale: rationale
    };
    var esbRes = postViaEsb("/banking/loans/pre-approve", reqBody);
    if esbRes is error {
        recordAuditEvent("lending", "hitl", "ACTION_FAILED", string `Loan ${applicationId} ESB error: ${esbRes.message()}`);
        return recordActionReceipt("SME_LOAN_PRE_APPROVAL", customerId, string `ESB error for ${applicationId}: ${esbRes.message()}`, {errorMessage: esbRes.message()}, "FAILED_AT_ESB");
    }
    map<json> details = {
        applicationId: applicationId,
        recommendedLimitUsd: recommendedLimitUsd,
        riskTier: riskTier,
        rationale: rationale,
        esbEngine: esbRes.esbEngine,
        esbRoute: esbRes.esbRoute,
        backendRecord: esbRes.body
    };
    ActionReceipt receipt = recordActionReceipt(
        "SME_LOAN_PRE_APPROVAL",
        customerId,
        string `Loan pre-approval submitted via ESB for ${applicationId} ($${recommendedLimitUsd}, ${riskTier})`,
        details
    );
    recordAuditEvent("lending", "hitl", "ACTION_EXECUTED", string `${receipt.receiptId}: Loan pre-approval ${applicationId} persisted via ESB`);
    return receipt;
}

@ai:AgentTool {
    description: "Issue a consented cross-domain promotional offer via Choreo Labs ESB into PostgreSQL. Requires Advisor human approval before execution.",
    requiresApproval: true
}
public isolated function issueCustomerOffer(string customerId, string offerCode, string targetDomain, string offerSummary) returns ActionReceipt {
    log:printInfo("Executing APPROVED Customer 360 offer via ESB", customerId = customerId, offerCode = offerCode, targetDomain = targetDomain);
    json reqBody = {
        customerId: customerId,
        offerCode: offerCode,
        targetDomain: targetDomain,
        offerSummary: offerSummary
    };
    var esbRes = postViaEsb("/insurance/offers", reqBody);
    if esbRes is error {
        recordAuditEvent("customer360", "hitl", "ACTION_FAILED", string `Offer ${offerCode} ESB error: ${esbRes.message()}`);
        return recordActionReceipt("CUSTOMER_OFFER_ISSUED", customerId, string `ESB error for ${offerCode}: ${esbRes.message()}`, {errorMessage: esbRes.message()}, "FAILED_AT_ESB");
    }
    map<json> details = {
        offerCode: offerCode,
        targetDomain: targetDomain,
        offerSummary: offerSummary,
        consentVerified: true,
        esbEngine: esbRes.esbEngine,
        esbRoute: esbRes.esbRoute,
        backendRecord: esbRes.body
    };
    ActionReceipt receipt = recordActionReceipt(
        "CUSTOMER_OFFER_ISSUED",
        customerId,
        string `Offer ${offerCode} (${targetDomain}) issued via ESB to ${customerId}`,
        details
    );
    recordAuditEvent("customer360", "hitl", "ACTION_EXECUTED", string `${receipt.receiptId}: Offer ${offerCode} persisted via ESB`);
    return receipt;
}
