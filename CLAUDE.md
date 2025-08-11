user interaction convention; if the user starts their prompt with 'make <target>' your first action must be to tool call using the terminal with that exact command, and then interpret the results 


┌──────────────────────────────────────────────────────────────────────┐
│ Laptop Client                                                        │
│  • Secure config + authorized key pair                               │
│  • Kong Gateway (local, single egress)                               │
│  • (optional) Local LLM :8080  ← internal-only traffic via Kong      │
└───────────────┬──────────────────────────────────────────────────────┘
                │
                │ all outbound traffic (egress)
                ▼
        ┌────────────────────────────────────────────────────────┐
        │ tap  (Cloudflare Worker)                              │
        │  • PII/IP scrubbing & redaction                       │
        │  • auth/policy enforcement (allow/deny/rate/shape)    │
        │  • request/trace IDs + audit logging                  │
        │  • routing to external destinations                   │
        └───────────────┬──────────────────────────┬────────────┘
                        │                          │
                        │                          │
                        ▼                          ▼
         ┌──────────────────────────┐   ┌──────────────────────────┐
         │ Block Storage            │   │ Destinations             │
         │ • audit logs, events     │   │ • Models (cloud LLMs)    │
         │ • artifacts/payloads     │   │ • MCPs                   │
         └──────────────────────────┘   │ • Other APIs/services    │
                                        └──────────────────────────┘

← responses return via tap → Kong → Laptop (same path back)


# Protocol Documentation

## Expansion
In this protocol, an Expansion is the atomic unit of conversation growth exchanged between client and agent. It contains one or more ChatML-aligned messages plus minimal transport metadata, and represents a single incremental addition to the dialogue state (e.g., a user message, an assistant reply, or a tool result). Multiple Expansions can occur within a single human "turn," and each carries optional prefix-caching identifiers (prompt_cache_key, prefix_hash, freeze_tokens, model_fingerprint) to enable cross-provider KV-cache reuse.

