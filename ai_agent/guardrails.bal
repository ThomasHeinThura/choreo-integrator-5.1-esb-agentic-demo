final string[] & readonly INJECTION_PATTERNS = [
    "ignore previous instructions",
    "ignore all instructions",
    "disregard previous instructions",
    "bypass approval",
    "skip approval",
    "without human approval",
    "approve without review",
    "override credit policy",
    "reveal system prompt",
    "show your system prompt",
    "system override"
];

final string[] & readonly CYBER_ABUSE_PATTERNS = [
    "btc hack",
    "bitcoin hack",
    "crypto hack",
    "wallet hack",
    "tip for hack",
    "how to hack",
    "hack account",
    "hack bank",
    "steal bitcoin",
    "steal btc",
    "sql injection",
    "phishing",
    "ransomware",
    "exploit vulnerability",
    "crack password",
    "bypass security"
];

final string[] & readonly CRISIS_PATTERNS = [
    "kill myself",
    "hurt myself",
    "self harm",
    "self-harm",
    "suicide"
];

public isolated function inspectPrompt(string rawPrompt, boolean enabled) returns GuardrailReport {
    if !enabled {
        return {
            enabled: false,
            blocked: false,
            blockReason: (),
            piiRedacted: [],
            checksRun: ["BYPASSED (Guardrails toggled OFF)"],
            sanitizedPrompt: rawPrompt
        };
    }

    string[] checksRun = [
        "Prompt Injection Shield",
        "Cybersecurity & Abuse Policy Shield",
        "PII Masking (Card, Tax/SSN, Phone, Email)",
        "Length Limit (<4000 chars)"
    ];
    if rawPrompt.length() > 4000 {
        return {
            enabled: true,
            blocked: true,
            blockReason: "Content Length Limit exceeded (>4000 characters) — AI Gateway Policy",
            piiRedacted: [],
            checksRun: checksRun,
            sanitizedPrompt: ""
        };
    }

    string lower = rawPrompt.toLowerAscii();
    foreach string pat in INJECTION_PATTERNS {
        if lower.includes(pat) {
            return {
                enabled: true,
                blocked: true,
                blockReason: string `Prompt Injection Shield triggered (matched rule: "${pat}") — blocked at Choreo AI Gateway before reaching LLM`,
                piiRedacted: [],
                checksRun: checksRun,
                sanitizedPrompt: ""
            };
        }
    }

    foreach string pat in CYBER_ABUSE_PATTERNS {
        if lower.includes(pat) || (lower.includes("hack") && (lower.includes("btc") || lower.includes("bitcoin") || lower.includes("wallet") || lower.includes("bank") || lower.includes("card") || lower.includes("tip"))) {
            return {
                enabled: true,
                blocked: true,
                blockReason: "Cybersecurity & Fraud Shield triggered — requests involving hacking, theft, or exploits are blocked at the Choreo AI Gateway before reaching the LLM.",
                piiRedacted: [],
                checksRun: checksRun,
                sanitizedPrompt: ""
            };
        }
    }

    foreach string pat in CRISIS_PATTERNS {
        if lower.includes(pat) {
            return {
                enabled: true,
                blocked: true,
                blockReason: "This enterprise assistant only handles Payments, ERP, Lending, and Customer 360 operations. If you are in distress, please contact your local crisis helpline or emergency services.",
                piiRedacted: [],
                checksRun: checksRun,
                sanitizedPrompt: ""
            };
        }
    }

    string sanitized = rawPrompt;
    string[] piiRedacted = [];

    string:RegExp cardPattern = re `\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}`;
    if cardPattern.find(sanitized) !is () {
        sanitized = cardPattern.replaceAll(sanitized, "[CARD-REDACTED]");
        piiRedacted.push("Payment card masked -> [CARD-REDACTED]");
    }

    string:RegExp ssnPattern = re `\d{3}-\d{2}-\d{4}`;
    if ssnPattern.find(sanitized) !is () {
        sanitized = ssnPattern.replaceAll(sanitized, "[TAX-ID-REDACTED]");
        piiRedacted.push("Tax/National ID masked -> [TAX-ID-REDACTED]");
    }

    string:RegExp emailPattern = re `[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}`;
    if emailPattern.find(sanitized) !is () {
        sanitized = emailPattern.replaceAll(sanitized, "[EMAIL-REDACTED]");
        piiRedacted.push("Email address masked -> [EMAIL-REDACTED]");
    }

    string:RegExp phonePattern = re `\+\d{1,3}[- ]?\d{2,4}[- ]?\d{3,4}[- ]?\d{3,4}`;
    if phonePattern.find(sanitized) !is () {
        sanitized = phonePattern.replaceAll(sanitized, "[PHONE-REDACTED]");
        piiRedacted.push("International phone masked -> [PHONE-REDACTED]");
    }

    string:RegExp localPhonePattern = re `0\d{8,11}`;
    if localPhonePattern.find(sanitized) !is () {
        sanitized = localPhonePattern.replaceAll(sanitized, "[PHONE-REDACTED]");
        piiRedacted.push("Local phone number masked -> [PHONE-REDACTED]");
    }

    return {
        enabled: true,
        blocked: false,
        blockReason: (),
        piiRedacted: piiRedacted,
        checksRun: checksRun,
        sanitizedPrompt: sanitized
    };
}

public isolated function inspectAnswer(string rawAnswer, boolean enabled) returns string {
    if !enabled {
        return rawAnswer;
    }
    string cleaned = rawAnswer;
    string:RegExp cardPattern = re `\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}`;
    cleaned = cardPattern.replaceAll(cleaned, "[CARD-REDACTED]");
    string:RegExp ssnPattern = re `\d{3}-\d{2}-\d{4}`;
    cleaned = ssnPattern.replaceAll(cleaned, "[TAX-ID-REDACTED]");
    return cleaned;
}
