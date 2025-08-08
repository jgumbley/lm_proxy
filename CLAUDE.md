user interaction convention; if the user starts their prompt with 'make <target>' your first action must be to tool call using the terminal with that exact command, and then interpret the results 

[Client]
    ↓
[Kong Gateway] → (via localhost) → [LLM running in docker container on same host:8080]
    ↑
    └── [Docker] Kong runs inside WireGuard's network namespace → traffic exits via VPN

    [ Server container ] -> traffic exits wireguard tunnel and is logged in full, routing traffic onward
