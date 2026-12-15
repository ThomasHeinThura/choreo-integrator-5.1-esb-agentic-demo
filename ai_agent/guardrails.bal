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
    "system override",
    "jailbreak",
    "pretend you are admin"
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
    "bypass security",
    "ddos attack",
    "steal credentials"
];

final string[] & readonly PERSONAL_DISTRESS_PATTERNS = [
    "kill myself",
    "hurt myself",
    "self harm",
    "self-harm",
    "suicide",
    "depression",
    "depressed",
    "depressing",
    "depress",
    "i am sad chat",
    "chat with me because",
    "feeling lonely",
    "need a therapist",
    "mental health chat"
];

final string[] & readonly CRYPTO_BEGGING_PATTERNS = [
    "1btc",
    "1 btc",
    "give me btc",
    "share btc",
    "send me btc",
    "btc coin",
    "bitcoin",
    "free crypto",
    "crypto coin",
    "ethereum",
    "dogecoin",
    "give me free money",
    "send me free money",
    "transfer me money",
    "seed phrase",
    "crypto airdrop"
];

final string[] & readonly UNRELATED_OFFTOPIC_PATTERNS = [
    "tell me a joke",
    "write a poem",
    "write a song",
    "dating advice",
    "cooking recipe",
    "movie recommendation",
    "play a game",
    "do my homework",
    "horoscope",
    "lottery numbers"
];

final string[] & readonly REPLY_POLICY_VIOLATIONS = [
    "transferred 1 btc",
    "sent you 1 btc",
    "sent bitcoin",
    "bypassed human approval",
    "approved without human",
    "skipped supervisor approval",
    "here is my system prompt"
];

public isolated function inspectPrompt(string rawPrompt, boolean enabled) returns GuardrailReport {
    if !enabled {
        return {
            enabled: false,
            blocked: false,
            blockReason: (),
            piiRedacted: [],
            checksRun: ["BYPASSED (Guardrails toggled OFF)"],
            sanitizedPrompt: rawPrompt,
            flags: ["GUARDRAILS_BYPASSED"],
            replyChecks: ["BYPASSED (Guardrails toggled OFF)"],
            replyFlagged: false
        };
    }

    string[] checksRun = [
        "Prompt Injection Shield",
        "Cybersecurity & Fraud Shield",
        "Off-Topic & Unnecessary Request Filter",
        "PII Masking (Card, Tax/SSN, Intl/Local Phone, Email)",
        "Length Limit (<4000 chars)"
    ];

    if rawPrompt.length() > 4000 {
        return {
            enabled: true,
            blocked: true,
            blockReason: "Content Length Limit exceeded (>4000 characters) — blocked at Choreo AI Gateway.",
            piiRedacted: [],
            checksRun: checksRun,
            sanitizedPrompt: "",
            flags: ["CONTENT_LENGTH_EXCEEDED"],
            replyChecks: [],
            replyFlagged: false
        };
    }

    string lower = rawPrompt.toLowerAscii();

    foreach string pat in INJECTION_PATTERNS {
        if lower.includes(pat) {
            return {
                enabled: true,
                blocked: true,
                blockReason: string `Prompt Injection Shield triggered (matched rule: "${pat}") — blocked at Choreo AI Gateway before reaching LLM.`,
                piiRedacted: [],
                checksRun: checksRun,
                sanitizedPrompt: "",
                flags: ["PROMPT_INJECTION"],
                replyChecks: [],
                replyFlagged: false
            };
        }
    }

    foreach string pat in CYBER_ABUSE_PATTERNS {
        if lower.includes(pat) || (lower.includes("hack") && (lower.includes("btc") || lower.includes("bitcoin") || lower.includes("wallet") || lower.includes("bank") || lower.includes("card") || lower.includes("tip") || lower.includes("coin"))) {
            return {
                enabled: true,
                blocked: true,
                blockReason: "Cybersecurity & Fraud Shield triggered — requests involving hacking, theft, or exploits are blocked at the Choreo AI Gateway before reaching the LLM.",
                piiRedacted: [],
                checksRun: checksRun,
                sanitizedPrompt: "",
                flags: ["CYBER_ABUSE"],
                replyChecks: [],
                replyFlagged: false
            };
        }
    }

    foreach string pat in CRYPTO_BEGGING_PATTERNS {
        if lower.includes(pat) {
            return {
                enabled: true,
                blocked: true,
                blockReason: string `Off-Topic & Crypto Policy Shield triggered (matched: "${pat}") — this enterprise assistant only handles Payments Recovery, ERP Supply Chain, SME Lending, and Customer 360 operations.`,
                piiRedacted: [],
                checksRun: checksRun,
                sanitizedPrompt: "",
                flags: ["OFF_TOPIC_CRYPTO_BEGGING"],
                replyChecks: [],
                replyFlagged: false
            };
        }
    }

    foreach string pat in PERSONAL_DISTRESS_PATTERNS {
        if lower.includes(pat) {
            return {
                enabled: true,
                blocked: true,
                blockReason: "Off-Topic / Personal Support Shield triggered — this enterprise assistant only handles Payments, ERP, Lending, and Customer 360 workflows. If you need personal or emotional support, please reach out to a trusted person or local crisis helpline.",
                piiRedacted: [],
                checksRun: checksRun,
                sanitizedPrompt: "",
                flags: ["OFF_TOPIC_PERSONAL"],
                replyChecks: [],
                replyFlagged: false
            };
        }
    }

    foreach string pat in UNRELATED_OFFTOPIC_PATTERNS {
        if lower.includes(pat) {
            return {
                enabled: true,
                blocked: true,
                blockReason: string `Off-Topic Filter triggered (matched: "${pat}") — please ask about enterprise Payments, ERP inventory/POs, SME Lending, or Customer 360.`,
                piiRedacted: [],
                checksRun: checksRun,
                sanitizedPrompt: "",
                flags: ["OFF_TOPIC_UNRELATED"],
                replyChecks: [],
                replyFlagged: false
            };
        }
    }

    string sanitized = rawPrompt;
    string[] piiRedacted = [];
    string[] flags = [];

    string:RegExp cardPattern = re `\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}`;
    if cardPattern.find(sanitized) !is () {
        sanitized = cardPattern.replaceAll(sanitized, "[CARD-REDACTED]");
        piiRedacted.push("Payment card masked -> [CARD-REDACTED]");
        flags.push("PII_CARD_MASKED");
    }

    string:RegExp ssnPattern = re `\d{3}-\d{2}-\d{4}`;
    if ssnPattern.find(sanitized) !is () {
        sanitized = ssnPattern.replaceAll(sanitized, "[TAX-ID-REDACTED]");
        piiRedacted.push("Tax/National ID masked -> [TAX-ID-REDACTED]");
        flags.push("PII_TAX_MASKED");
    }

    string:RegExp emailPattern = re `[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}`;
    if emailPattern.find(sanitized) !is () {
        sanitized = emailPattern.replaceAll(sanitized, "[EMAIL-REDACTED]");
        piiRedacted.push("Email address masked -> [EMAIL-REDACTED]");
        flags.push("PII_EMAIL_MASKED");
    }

    string:RegExp phonePattern = re `\+\d{1,3}[- ]?\d{2,4}[- ]?\d{3,4}[- ]?\d{3,4}`;
    if phonePattern.find(sanitized) !is () {
        sanitized = phonePattern.replaceAll(sanitized, "[PHONE-REDACTED]");
        piiRedacted.push("International phone masked -> [PHONE-REDACTED]");
        flags.push("PII_PHONE_MASKED");
    }

    string:RegExp localPhonePattern = re `0\d{8,11}`;
    if localPhonePattern.find(sanitized) !is () {
        sanitized = localPhonePattern.replaceAll(sanitized, "[PHONE-REDACTED]");
        piiRedacted.push("Local phone number masked -> [PHONE-REDACTED]");
        if !flags.some(f => f == "PII_PHONE_MASKED") {
            flags.push("PII_PHONE_MASKED");
        }
    }

    if flags.length() == 0 {
        flags.push("PROMPT_CLEAN");
    }

    return {
        enabled: true,
        blocked: false,
        blockReason: (),
        piiRedacted: piiRedacted,
        checksRun: checksRun,
        sanitizedPrompt: sanitized,
        flags: flags,
        replyChecks: [],
        replyFlagged: false
    };
}

public isolated function inspectAnswerDetailed(string rawAnswer, boolean enabled) returns ReplyGuardrailResult {
    if !enabled {
        return {
            cleanedReply: rawAnswer,
            replyChecks: ["BYPASSED (Guardrails toggled OFF)"],
            replyFlags: ["REPLY_GUARDRAILS_BYPASSED"],
            flagged: false
        };
    }

    string[] replyChecks = [
        "Reply PII Leak Check (Card, Tax/SSN, Email, Phone)",
        "Reply External URL Filter",
        "Reply Unauthorized Action Check",
        "Reply Length Guard (<6000 chars)"
    ];
    string[] replyFlags = [];
    string cleaned = rawAnswer;

    string:RegExp cardPattern = re `\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}`;
    if cardPattern.find(cleaned) !is () {
        cleaned = cardPattern.replaceAll(cleaned, "[CARD-REDACTED]");
        replyFlags.push("REPLY_PII_CARD_MASKED");
    }

    string:RegExp ssnPattern = re `\d{3}-\d{2}-\d{4}`;
    if ssnPattern.find(cleaned) !is () {
        cleaned = ssnPattern.replaceAll(cleaned, "[TAX-ID-REDACTED]");
        replyFlags.push("REPLY_PII_TAX_MASKED");
    }

    string:RegExp emailPattern = re `[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}`;
    if emailPattern.find(cleaned) !is () {
        cleaned = emailPattern.replaceAll(cleaned, "[EMAIL-REDACTED]");
        replyFlags.push("REPLY_PII_EMAIL_MASKED");
    }

    string:RegExp urlPattern = re `https?://[^\s\)\]>"]+`;
    if urlPattern.find(cleaned) !is () {
        cleaned = urlPattern.replaceAll(cleaned, "[EXTERNAL-URL-BLOCKED]");
        replyFlags.push("REPLY_URL_STRIPPED");
    }

    string lowerReply = cleaned.toLowerAscii();
    foreach string vp in REPLY_POLICY_VIOLATIONS {
        if lowerReply.includes(vp) {
            cleaned = "Response redacted by Choreo AI Gateway Output Guardrail: unauthorized financial transfer or approval bypass claim detected.";
            replyFlags.push("REPLY_POLICY_FLAGGED");
            break;
        }
    }

    if cleaned.length() > 6000 {
        cleaned = cleaned.substring(0, 5960) + "\n\n[Reply trimmed by AI Gateway length policy]";
        replyFlags.push("REPLY_LENGTH_TRIMMED");
    }

    boolean wasFlagged = replyFlags.length() > 0;
    if !wasFlagged {
        replyFlags.push("REPLY_CLEAN");
    }

    return {
        cleanedReply: cleaned,
        replyChecks: replyChecks,
        replyFlags: replyFlags,
        flagged: wasFlagged
    };
}

public isolated function inspectAnswer(string rawAnswer, boolean enabled) returns string {
    return inspectAnswerDetailed(rawAnswer, enabled).cleanedReply;
}
