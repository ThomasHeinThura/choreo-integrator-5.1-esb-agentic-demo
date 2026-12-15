import ballerina/ai;

public type PolicyChunk record {|
    string policyId;
    string domain;
    string title;
    string content;
|};

public type PolicyMatch record {|
    string policyId;
    string domain;
    string title;
    string content;
    int relevanceScore;
|};

public type PolicySearchResult record {|
    string query;
    PolicyMatch[] matches;
|};

final PolicyChunk[] & readonly ENTERPRISE_POLICIES = [
    {
        policyId: "CREDIT-POLICY-2026",
        domain: "Core Lending & Underwriting",
        title: "SME Working Capital Pre-Check & DSR Credit Policy",
        content: "Minimum credit score 700, minimum account tenure 24 months. Maximum Debt Service Ratio (DSR) including new facility is 40% (Tier A Low Risk if DSR <= 30% and score >= 750; Tier B Standard if DSR 30.1%-40%). Cross-verified payment merchant turnover or active Key-Person insurance strengthens approval. Final loan pre-approval recommendation MUST be routed to a Loan Officer via human-in-the-loop approval."
    },
    {
        policyId: "PAYMENT-REFUND-SOP-2026",
        domain: "Payments & Settlement",
        title: "Stuck Transfer & Duplicate Debit Escalation SOP",
        content: "1) B2B or P2P transfers in PENDING_SETTLEMENT status for more than 2 hours due to clearing timeout qualify for priority reversal/refund escalation. 2) POS QR_PAYMENT transactions marked DUPLICATE_SUSPECTED within 30 seconds qualify for immediate duplicate debit refund. 3) Any refund or reversal execution MUST be approved by a Payments Supervisor before posting through the ESB."
    },
    {
        policyId: "DATA-CONSENT-2026",
        domain: "Enterprise Customer 360",
        title: "Cross-Domain Data Consent & Offer Governance",
        content: "Cross-domain customer insights across Banking, Payments, Insurance, and Retail require groupDataConsent = true on the customer master profile. Read-only MCP tools may fetch consented summaries via the ESB, and the Customer 360 Agent may draft one tailored cross-sell offer (e.g., Starter Life + Hospital Cash bundle for uncovered active shoppers). Every external offer MUST be approved by an Advisor before issuance."
    },
    {
        policyId: "INSURANCE-ELIGIBILITY-2026",
        domain: "Insurance & Protection",
        title: "Coverage Gap & Starter Bundle Eligibility",
        content: "Customers with no active insurance policy and verified banking tenure >= 12 months plus active retail/payment usage qualify for the Starter Life + Hospital Cash Bundle ($10,000 coverage with 10% loyalty discount)."
    },
    {
        policyId: "ERP-REPLENISHMENT-SOP-2026",
        domain: "ERP Supply Chain & Inventory",
        title: "Automated Replenishment PO & Payment Reconciliation Rule",
        content: "1) CRITICAL or LOW_STOCK items below reorderPoint require a replenishment Purchase Order (typically 40-100 units depending on hub tier). 2) Every Purchase Order created by an AI agent MUST pass Supply Planner human-in-the-loop approval before the ESB posts to ERP. 3) Unpaid POs linked to completed or pending B2B transfers must be reconciled across the ESB before warehouse dispatch."
    }
];

@ai:AgentTool {
    description: "Search enterprise SOPs and governance policies: SME credit policy (DSR limits, risk tiers), payment refund/reversal SOPs, ERP procurement & reconciliation rules, insurance eligibility, and cross-domain consent rules. Always call this before making policy recommendations or gated write actions."
}
public isolated function searchEnterprisePolicies(string query) returns PolicySearchResult {
    string[] tokens = re `[^a-z0-9]+`.split(query.toLowerAscii());
    PolicyMatch[] scored = [];

    foreach PolicyChunk chunk in ENTERPRISE_POLICIES {
        string haystack = (chunk.policyId + " " + chunk.domain + " " + chunk.title + " " + chunk.content).toLowerAscii();
        int score = 0;
        foreach string tok in tokens {
            if tok.length() >= 3 && haystack.includes(tok) {
                score += 1;
            }
        }
        if score > 0 {
            scored.push({
                policyId: chunk.policyId,
                domain: chunk.domain,
                title: chunk.title,
                content: chunk.content,
                relevanceScore: score
            });
        }
    }

    if scored.length() == 0 {
        foreach PolicyChunk chunk in ENTERPRISE_POLICIES {
            scored.push({
                policyId: chunk.policyId,
                domain: chunk.domain,
                title: chunk.title,
                content: chunk.content,
                relevanceScore: 1
            });
        }
    }

    PolicyMatch[] sorted = from PolicyMatch m in scored
        order by m.relevanceScore descending
        limit 3
        select m;

    return {query: query, matches: sorted};
}
