#!/bin/bash

# Kong VPN Client Connection Script

CONFIG_FILE="kong-vpn.conf"
INTERFACE_NAME="kong-vpn"

check_wireguard() {
    if ! command -v wg &> /dev/null; then
        echo "❌ WireGuard not installed. Please install it first:"
        echo "   Ubuntu/Debian: sudo apt install wireguard"
        echo "   macOS: brew install wireguard-tools"
        echo "   Windows: Download from https://www.wireguard.com/install/"
        exit 1
    fi
}

connect() {
    if [ ! -f "$CONFIG_FILE" ]; then
        echo "❌ Config file $CONFIG_FILE not found"
        exit 1
    fi
    
    echo "🔌 Connecting to Kong VPN..."
    sudo wg-quick up "$CONFIG_FILE"
    
    if [ $? -eq 0 ]; then
        echo "✅ Connected! Kong services available at:"
        echo "   Proxy:  http://10.13.13.1:27000"
        echo "   Admin:  http://10.13.13.1:8001"
    else
        echo "❌ Connection failed"
        exit 1
    fi
}

disconnect() {
    echo "🔌 Disconnecting from Kong VPN..."
    sudo wg-quick down "$CONFIG_FILE"
    
    if [ $? -eq 0 ]; then
        echo "✅ Disconnected"
    else
        echo "❌ Disconnect failed"
        exit 1
    fi
}

status() {
    echo "🔍 VPN Status:"
    sudo wg show 2>/dev/null || echo "Not connected"
}

case "${1:-connect}" in
    connect|up)
        check_wireguard
        connect
        ;;
    disconnect|down)
        disconnect
        ;;
    status)
        status
        ;;
    *)
        echo "Usage: $0 {connect|disconnect|status}"
        echo "  connect    - Connect to Kong VPN (default)"
        echo "  disconnect - Disconnect from Kong VPN"
        echo "  status     - Show VPN connection status"
        exit 1
        ;;
esac