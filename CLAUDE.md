[Client]
    ↓
[Kong Gateway] → (via localhost) → [LLM running in docker container on same host:8080]
    ↑
    └── [Docker] Kong runs inside WireGuard's network namespace → traffic exits via VPN

    [ Server container ] -> traffic exits wireguard tunnel and is logged in full, routing traffic onward
