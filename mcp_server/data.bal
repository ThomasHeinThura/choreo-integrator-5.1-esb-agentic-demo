import ballerina/http;
import ballerina/url;

configurable string esbBaseUrl = "http://localhost:8290/esb/v1";

public final http:Client esbClient = check new (esbBaseUrl, timeout = 20);

public type McpError record {|
    string 'error;
    string message;
    string[] validCustomerIds = ["CUST-1001", "CUST-1002", "CUST-1003"];
|};

public type McpLoanApp record {
    string applicationId;
    decimal requestedAmountUsd;
    int tenureMonths;
    decimal estimatedNewEmiUsd;
    decimal projectedDsrPercent;
    string purpose;
    string status;
};

public type McpBankingProfile record {
    string customerId;
    string customerName;
    string segment;
    string city;
    string accountId;
    decimal balanceUsd;
    int accountTenureMonths;
    decimal avgMonthlyInflowUsd;
    decimal existingLoanEmiUsd;
    decimal currentDsrPercent;
    int creditScore;
    boolean groupDataConsent;
    McpLoanApp? pendingLoanApplication;
};

public type McpPaymentTransaction record {
    string transactionId;
    string timestamp;
    string counterparty;
    decimal amountUsd;
    string 'type;
    string status;
    string note;
    string? erpPoNumber = ();
    boolean reconciled = false;
};

public type McpPaymentProfile record {
    string customerId;
    string customerName;
    string walletId;
    decimal balanceUsd;
    string kycTier;
    decimal monthlyMerchantVolumeUsd;
    McpPaymentTransaction[] recentTransactions;
};

public type McpInsurancePolicy record {
    string policyId;
    string planName;
    decimal sumAssuredUsd;
    string status;
    string openClaims;
};

public type McpInsuranceProfile record {
    string customerId;
    string customerName;
    boolean hasActivePolicy;
    McpInsurancePolicy[] policies;
    string eligibilityNote;
};

public type McpRetailProfile record {
    string customerId;
    string customerName;
    string loyaltyTier;
    int monthlyVisits;
    decimal monthlySpendUsd;
    decimal avgBasketUsd;
    string primaryStore;
    string[] topCategories;
    string stockOrOpsAlert;
};

public type McpCustomerSummary record {
    string customer_id;
    string customer_name;
    string business_name;
    string segment;
    string city;
    string bank_account_id;
    decimal balance_usd;
    decimal current_dsr_percent;
    int credit_score;
    boolean group_data_consent;
    string loyalty_tier;
    string primary_store;
    string stock_or_ops_alert;
};

public type McpCustomerSearchResult record {
    McpCustomerSummary[] items;
    int total;
    int page;
    int 'limit;
};

public type McpErpInventoryAlert record {
    string inventoryId;
    string sku;
    string productName;
    string supplier;
    decimal unitPriceUsd;
    string locationName;
    string city;
    int stockQty;
    int reorderPoint;
    string status;
};

public type McpErpInventoryAlerts record {
    int totalAlerts;
    McpErpInventoryAlert[] alerts;
};

public type McpErpPurchaseOrder record {
    string po_number;
    string customer_id;
    string supplier;
    string store_location;
    string sku;
    string? product_name = ();
    int quantity;
    decimal total_amount_usd;
    string status;
    string payment_status;
    string? linked_tx_id = ();
    string requested_by;
    string source_channel;
};

public type McpFlaggedPayment record {
    string transactionId;
    string customerId;
    string customerName;
    string timestamp;
    string counterparty;
    decimal amountUsd;
    string 'type;
    string status;
    string note;
    string? erpPoNumber = ();
};

public type McpFlaggedPaymentsQueue record {
    int totalFlagged;
    McpFlaggedPayment[] items;
};

public type McpErpOrdersResult record {
    McpErpPurchaseOrder[] items;
    int total;
    int page;
    int 'limit;
};

public isolated function normalizeCustomerId(string rawId) returns string => rawId.trim().toUpperAscii();

public isolated function encodeQueryParam(string raw) returns string {
    string|url:Error encoded = url:encode(raw.trim(), "UTF-8");
    return encoded is string ? encoded : "ALL";
}

public isolated function fetchEsbJson(string path) returns json|error {
    http:Response|http:ClientError resp = esbClient->get(path);
    if resp is http:ClientError {
        return error(string `Choreo Labs ESB call failed for ${path}: ${resp.message()}`);
    }
    json|http:ClientError payload = resp.getJsonPayload();
    if payload is http:ClientError {
        return error(string `ESB returned non-JSON response (HTTP ${resp.statusCode}) for ${path}`);
    }
    if resp.statusCode >= 400 {
        string errMsg = payload.toJsonString();
        if payload is map<json> {
            json detail = payload["detail"];
            if detail is map<json> && detail["message"] is string {
                errMsg = <string>detail["message"];
            } else if detail is string {
                errMsg = detail;
            }
        }
        return error(errMsg);
    }
    return payload;
}
