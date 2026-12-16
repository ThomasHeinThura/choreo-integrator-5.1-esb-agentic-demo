import ballerina/log;
import ballerina/mcp;
import ballerinax/metrics.logs as _;
import wso2/icp.runtime.bridge as _;

listener mcp:StreamableHttpListener mcpListener = new (9091);

isolated function toMcpError(error err) returns McpError => {
    'error: "ESB_OR_DATA_ERROR",
    message: err.message()
};

@mcp:StreamableHttpServiceConfig {
    info: {
        name: "Choreo Labs Enterprise Core & ERP MCP Server",
        version: "2.0.0"
    },
    sessionMode: mcp:STATELESS
}
service mcp:StreamableHttpService /mcp on mcpListener {

    @mcp:Tool {
        description: "Search across 500+ enterprise customers in PostgreSQL (via Choreo Labs ESB) by customer ID, name, business, city, or primary hub."
    }
    remote isolated function searchCustomers(string query, int maxResults = 10) returns McpCustomerSearchResult|McpError {
        int lim = maxResults > 0 && maxResults <= 50 ? maxResults : 10;
        string q = query.trim().length() > 0 ? encodeQueryParam(query) : "ALL";
        log:printInfo("MCP -> ESB: searchCustomers", query = query, maxResults = lim);
        json|error res = fetchEsbJson(string `/customers/search?q=${q}&limit=${lim}`);
        if res is error {
            return toMcpError(res);
        }
        McpCustomerSearchResult|error typed = res.cloneWithType(McpCustomerSearchResult);
        return typed is error ? toMcpError(typed) : typed;
    }

    @mcp:Tool {
        description: "Read-only lookup (via Choreo Labs ESB) of banking account balance, monthly inflow, existing loan EMI, DSR%, credit score, data consent flag, and any pending SME loan application for a customerId (e.g. CUST-1001..CUST-1500)."
    }
    remote isolated function getBankingAndLoanProfile(string customerId) returns McpBankingProfile|McpError {
        string id = normalizeCustomerId(customerId);
        log:printInfo("MCP -> ESB: getBankingAndLoanProfile", customerId = id);
        json|error res = fetchEsbJson(string `/banking/customers/${encodeQueryParam(id)}`);
        if res is error {
            return toMcpError(res);
        }
        McpBankingProfile|error typed = res.cloneWithType(McpBankingProfile);
        return typed is error ? toMcpError(typed) : typed;
    }

    @mcp:Tool {
        description: "Read-only lookup (via Choreo Labs ESB) of payment wallet balance, KYC tier, monthly merchant volume, and recent transactions (including stuck, timeout, or duplicate debits and linked ERP POs) for a customerId."
    }
    remote isolated function getPaymentWalletAndTransactions(string customerId) returns McpPaymentProfile|McpError {
        string id = normalizeCustomerId(customerId);
        log:printInfo("MCP -> ESB: getPaymentWalletAndTransactions", customerId = id);
        json|error res = fetchEsbJson(string `/payments/customers/${encodeQueryParam(id)}`);
        if res is error {
            return toMcpError(res);
        }
        McpPaymentProfile|error typed = res.cloneWithType(McpPaymentProfile);
        return typed is error ? toMcpError(typed) : typed;
    }

    @mcp:Tool {
        description: "Read-only lookup (via Choreo Labs ESB) of the enterprise-wide flagged payment queue (PENDING_SETTLEMENT, DUPLICATE_SUSPECTED, CLEARING_TIMEOUT) across all 1,200+ transactions. Use this whenever a user asks 'any issues or queue?' without giving a customer ID."
    }
    remote isolated function getFlaggedPaymentsQueue(int maxResults = 10) returns McpFlaggedPaymentsQueue|McpError {
        int lim = maxResults > 0 && maxResults <= 30 ? maxResults : 10;
        log:printInfo("MCP -> ESB: getFlaggedPaymentsQueue", maxResults = lim);
        json|error res = fetchEsbJson(string `/payments/flagged?limit=${lim}`);
        if res is error {
            return toMcpError(res);
        }
        McpFlaggedPaymentsQueue|error typed = res.cloneWithType(McpFlaggedPaymentsQueue);
        return typed is error ? toMcpError(typed) : typed;
    }

    @mcp:Tool {
        description: "Read-only lookup (via Choreo Labs ESB) of active insurance policies, coverage sum assured, open claims, and cross-sell eligibility for a customerId."
    }
    remote isolated function getInsurancePolicies(string customerId) returns McpInsuranceProfile|McpError {
        string id = normalizeCustomerId(customerId);
        log:printInfo("MCP -> ESB: getInsurancePolicies", customerId = id);
        json|error res = fetchEsbJson(string `/insurance/customers/${encodeQueryParam(id)}`);
        if res is error {
            return toMcpError(res);
        }
        McpInsuranceProfile|error typed = res.cloneWithType(McpInsuranceProfile);
        return typed is error ? toMcpError(typed) : typed;
    }

    @mcp:Tool {
        description: "Read-only lookup (via Choreo Labs ESB) of retail loyalty tier, visit frequency, monthly spend, top categories, and store/stock alerts for a customerId."
    }
    remote isolated function getRetailLoyaltyProfile(string customerId) returns McpRetailProfile|McpError {
        string id = normalizeCustomerId(customerId);
        log:printInfo("MCP -> ESB: getRetailLoyaltyProfile", customerId = id);
        json|error res = fetchEsbJson(string `/retail/customers/${encodeQueryParam(id)}`);
        if res is error {
            return toMcpError(res);
        }
        McpRetailProfile|error typed = res.cloneWithType(McpRetailProfile);
        return typed is error ? toMcpError(typed) : typed;
    }

    @mcp:Tool {
        description: "Read-only lookup (via Choreo Labs ESB) of live CRITICAL and LOW_STOCK ERP inventory alerts across regional retail stores and fulfillment hubs."
    }
    remote isolated function getErpInventoryAlerts() returns McpErpInventoryAlerts|McpError {
        log:printInfo("MCP -> ESB: getErpInventoryAlerts");
        json|error res = fetchEsbJson("/erp/inventory/alerts");
        if res is error {
            return toMcpError(res);
        }
        McpErpInventoryAlerts|error typed = res.cloneWithType(McpErpInventoryAlerts);
        return typed is error ? toMcpError(typed) : typed;
    }

    @mcp:Tool {
        description: "Read-only lookup (via Choreo Labs ESB) of ERP Purchase Orders across suppliers and hubs. Optional status filter: ALL, OPEN, PENDING_PAYMENT, APPROVED_FOR_DISPATCH, RECONCILED, DISPATCHED, DELIVERED."
    }
    remote isolated function getErpPurchaseOrders(string status = "ALL", int maxResults = 15) returns McpErpOrdersResult|McpError {
        int lim = maxResults > 0 && maxResults <= 50 ? maxResults : 15;
        string st = status.trim().length() > 0 ? encodeQueryParam(status.trim().toUpperAscii()) : "ALL";
        log:printInfo("MCP -> ESB: getErpPurchaseOrders", status = st, maxResults = lim);
        json|error res = fetchEsbJson(string `/erp/orders?status=${st}&limit=${lim}`);
        if res is error {
            return toMcpError(res);
        }
        McpErpOrdersResult|error typed = res.cloneWithType(McpErpOrdersResult);
        return typed is error ? toMcpError(typed) : typed;
    }
}
