FROM alpine:latest

RUN apk add --no-cache \
    wireguard-tools \
    curl \
    bash \
    iproute2 \
    iptables

COPY kong-vpn.conf /etc/wireguard/
COPY connect.sh /usr/local/bin/

WORKDIR /app

CMD ["bash"]