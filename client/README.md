# Kong VPN Client

Connect to the Kong API Gateway via WireGuard VPN.

## Setup

1. Install WireGuard:
   ```bash
   # Ubuntu/Debian
   sudo apt install wireguard
   
   # macOS
   brew install wireguard-tools
   
   # Windows
   # Download from https://www.wireguard.com/install/
   ```

2. Connect to Kong:
   ```bash
   make client-connect
   ```

3. Access Kong services:
   - **Proxy**: http://10.13.13.1:27000
   - **Admin**: http://10.13.13.1:8001

## Commands

- `make client-connect` - Connect to VPN
- `make client-disconnect` - Disconnect from VPN  
- `make client-status` - Check connection status

## Testing Connection

```bash
# Test Kong proxy
curl http://10.13.13.1:27000

# Test Kong admin API
curl http://10.13.13.1:8001
```