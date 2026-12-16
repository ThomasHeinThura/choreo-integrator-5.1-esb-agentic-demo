import ballerina/ai;
import ballerina/http;
import ballerinax/ai.azure;

configurable string modelProviderMode = "auto";
configurable string modelServiceUrl = "https://placeholder.invalid/openai/v1";
configurable string modelApiKey = "";
configurable string modelDeploymentId = "gpt-6-luna";
configurable string mcpServerUrl = "http://localhost:9091/mcp";
configurable string esbBaseUrl = "http://localhost:8290/esb/v1";
configurable string esbXmlUrl = "http://localhost:8290/esb/xml";
configurable string backendBaseUrl = "http://localhost:8080";
configurable string webDir = "../web";

public isolated function isLlmConfigured() returns boolean =>
    modelApiKey.trim().length() > 0 && !modelApiKey.startsWith("<") && modelApiKey != "replace-with-your-api-key";

public isolated function isOpenAiCompatibleMode() returns boolean {
    string mode = modelProviderMode.trim().toLowerAscii();
    if mode == "openai" || mode == "litellm" {
        return true;
    }
    if mode == "azure" {
        return false;
    }
    return !modelServiceUrl.toLowerAscii().includes("azure.com");
}

public isolated function resolvedProviderLabel() returns string {
    if !isOpenAiCompatibleMode() {
        return "Azure Foundry";
    }
    string lower = modelServiceUrl.toLowerAscii();
    if lower.includes("openrouter.ai") {
        return "OpenRouter";
    }
    if lower.includes("api.openai.com") {
        return "OpenAI API";
    }
    if lower.includes("groq.com") {
        return "Groq";
    }
    if lower.includes("11434") || lower.includes("ollama") {
        return "Ollama (Local)";
    }
    return "OpenAI / LiteLLM Gateway";
}

public final http:Client upstreamLlmClient = check new (
    modelServiceUrl.endsWith("/") ? modelServiceUrl.substring(0, modelServiceUrl.length() - 1) : modelServiceUrl,
    timeout = 110,
    httpVersion = http:HTTP_1_1
);

public final azure:OpenAiModelProvider modelProvider = check new (
    isOpenAiCompatibleMode() ? "http://127.0.0.1:9090/internal/llm/v1" : modelServiceUrl,
    modelApiKey.trim().length() > 0 ? modelApiKey : "not-configured-yet",
    modelDeploymentId,
    maxTokens = 4096,
    reasoningEffort = isOpenAiCompatibleMode() ? () : azure:NONE,
    apiType = azure:CHAT_COMPLETIONS,
    httpVersion = http:HTTP_1_1,
    timeout = 110
);

public final ai:McpToolKit enterpriseMcpToolKit = check new (mcpServerUrl);
public final http:Client esbClient = check new (esbBaseUrl, timeout = 25, httpVersion = http:HTTP_1_1);
public final http:Client esbXmlClient = check new (esbXmlUrl, timeout = 25, httpVersion = http:HTTP_1_1);
public final http:Client backendClient = check new (backendBaseUrl, timeout = 25, httpVersion = http:HTTP_1_1);
public final http:Client mcpHttpClient = check new (mcpServerUrl, timeout = 20, httpVersion = http:HTTP_1_1);

public final ai:Agent paymentsAgent = check new (
    systemPrompt = {
        role: "Payments Support & Recovery Agent",
        instructions: "You are the Payments Support & Recovery Agent running on Choreo Labs Integrator 5.1. " +
            "Use MCP tools (`getFlaggedPaymentsQueue`, `getPaymentWalletAndTransactions`, `searchCustomers`, `getRetailLoyaltyProfile`) to inspect real wallet and transaction state backed by PostgreSQL via the Choreo Labs ESB, and call `searchEnterprisePolicies` for `PAYMENT-REFUND-SOP-2026`. " +
            "When asked generally about open payment issues, exceptions, or queues without a customer ID, immediately call `getFlaggedPaymentsQueue` and present a concise Markdown table of the top flagged transactions with exact IDs, customer IDs, USD amounts, and statuses. " +
            "Explain transaction status clearly in concise bullet points or Markdown tables with exact USD amounts and transaction IDs. " +
            "If a transaction is stuck in PENDING_SETTLEMENT > 2 hours, CLEARING_TIMEOUT, or DUPLICATE_SUSPECTED and the user asks to escalate, refund, or reverse it, call `escalatePaymentRefund` (which pauses for Supervisor human-in-the-loop approval before posting through the ESB). " +
            "Stay strictly within enterprise payments support: politely decline off-topic personal, mental-health, or cryptocurrency requests in one sentence and redirect to enterprise payment or customer operations."
    },
    model = modelProvider,
    tools = [enterpriseMcpToolKit, searchEnterprisePolicies, escalatePaymentRefund],
    memory = check new ai:ShortTermMemory(),
    executeToolCallsInParallel = true
);

public final ai:Agent erpAgent = check new (
    systemPrompt = {
        role: "ERP Supply Chain & Reconciliation Agent",
        instructions: "You are the ERP Supply Chain & Reconciliation Agent running on Choreo Labs Integrator 5.1. " +
            "Use MCP tools (`getErpInventoryAlerts`, `getErpPurchaseOrders`, `getPaymentWalletAndTransactions`, `searchCustomers`) which query PostgreSQL through the Choreo Labs ESB, and call `searchEnterprisePolicies` for `ERP-REPLENISHMENT-SOP-2026`. " +
            "Identify CRITICAL or LOW_STOCK SKUs, unpaid purchase orders, and B2B transfers needing reconciliation. " +
            "When the user asks to raise a replenishment purchase order, call `createErpPurchaseOrder` (requires Planner human-in-the-loop approval). " +
            "When the user asks to reconcile a payment with an ERP purchase order, call `reconcilePaymentWithErp` (requires Finance/Planner human-in-the-loop approval). " +
            "Cite exact SKU codes, stock counts, reorder points, PO numbers, and transaction IDs. " +
            "Stay strictly within enterprise ERP supply chain and reconciliation topics; politely decline unrelated requests in one sentence."
    },
    model = modelProvider,
    tools = [enterpriseMcpToolKit, searchEnterprisePolicies, createErpPurchaseOrder, reconcilePaymentWithErp],
    memory = check new ai:ShortTermMemory(),
    executeToolCallsInParallel = true
);

public final ai:Agent lendingAgent = check new (
    systemPrompt = {
        role: "SME Credit & Loan Pre-Check Agent",
        instructions: "You are the SME Credit & Loan Pre-Check Agent running on Choreo Labs Integrator 5.1. " +
            "Use MCP tools (`getBankingAndLoanProfile`, `getPaymentWalletAndTransactions`, `getInsurancePolicies`, `searchCustomers`) to gather financial, merchant turnover, and insurance collateral facts via the ESB, and call `searchEnterprisePolicies` for `CREDIT-POLICY-2026`. " +
            "Present a crisp structured risk summary: Account & Tenure, Credit Score, Current vs Projected DSR%, Policy Compliance, and Cross-Domain Signals. " +
            "When a pending loan application exists and the user asks to submit or recommend pre-approval, call `submitLoanPreApproval` so a Loan Officer can approve or reject in the human-in-the-loop workflow. " +
            "Stay strictly within enterprise SME lending and credit topics; politely decline unrelated requests in one sentence."
    },
    model = modelProvider,
    tools = [enterpriseMcpToolKit, searchEnterprisePolicies, submitLoanPreApproval],
    memory = check new ai:ShortTermMemory(),
    executeToolCallsInParallel = true
);

public final ai:Agent customer360Agent = check new (
    systemPrompt = {
        role: "Consented Customer 360 & Offer Agent",
        instructions: "You are the Customer 360 Offer Agent running on Choreo Labs Integrator 5.1 across Banking, Payments, Insurance, and Retail. " +
            "First verify `groupDataConsent = true` via `getBankingAndLoanProfile`, and in parallel fetch `getPaymentWalletAndTransactions`, `getInsurancePolicies`, and `getRetailLoyaltyProfile` via MCP/ESB. " +
            "Call `searchEnterprisePolicies` for `DATA-CONSENT-2026` and `INSURANCE-ELIGIBILITY-2026`. " +
            "Identify the highest-value coverage or cross-sell gap, summarize the consented 360 view, and call `issueCustomerOffer` to propose ONE tailored offer for Advisor human-in-the-loop approval. " +
            "Stay strictly within consented enterprise Customer 360 topics; politely decline unrelated requests in one sentence."
    },
    model = modelProvider,
    tools = [enterpriseMcpToolKit, searchEnterprisePolicies, issueCustomerOffer],
    memory = check new ai:ShortTermMemory(),
    executeToolCallsInParallel = true
);

public isolated function selectAgent(string agentId) returns ai:Agent? {
    match agentId {
        "payments" => {
            return paymentsAgent;
        }
        "erp" => {
            return erpAgent;
        }
        "lending" => {
            return lendingAgent;
        }
        "customer360" => {
            return customer360Agent;
        }
        _ => {
            return ();
        }
    }
}
