export COMPOSE_PROGRESS=plain

define success
	@printf "\033[32m\n%s > \033[33m%s\033[0m completed\n\033[90m{{{ %s | %s | user=%s | host=%s | procid=%s | parentproc=%s }}}\033[0m\n" "$$(echo "🛸 ⭐ ✨ 🚀 🛰️"|cut -d' ' -f$$(($$(od -An -N2 -tu2 /dev/urandom|tr -d ' ')%5+1)))" "$(@)" "$$(date +%Y-%m-%d_%H:%M:%S)" "$$(whoami)" "$$(hostname)" "$$$$" "$$(ps -o ppid= -p $$$$)";tput sgr0
endef

.DEFAULT_GOAL := up

up:
	@docker-compose up -d > logs/kong.log 2>&1
	$(call success)

up-bg: up

up-fg:
	docker-compose up
	$(call success)

down:
	docker-compose down
	$(call success)

kill:
	@if docker ps --filter "name=kong-kong-1" --format "{{.ID}}" | grep -q .; then \
		docker-compose stop; \
		echo "Stopped Kong containers"; \
	else \
		echo "No Kong containers running"; \
	fi
	$(call success)

status:
	@if docker ps --filter "name=kong-kong-1" --format "{{.ID}} {{.Names}}" | grep -q .; then \
		echo "Kong is running:"; \
		docker ps --filter "name=kong-kong-1" --format "  {{.ID}} {{.Names}} ({{.Status}})" ; \
	else \
		echo "Kong not running"; \
	fi

logs:
	@if docker ps --filter "name=kong-kong-1" --format "{{.ID}}" | grep -q .; then \
		docker-compose logs -f; \
	else \
		echo "No Kong containers running"; \
	fi

.venv:
	uv venv .venv
	. .venv/bin/activate && uv pip install -r requirements.txt
	$(call success)

clean:
	docker-compose down --volumes --remove-orphans
	docker system prune -f
	rm -rf .venv
	$(call success)

digest:
	git ls-files | grep -E '(\.(py|md|txt|js|ts|json|tf|yml|yaml|css|hcl))|(Makefile|Dockerfile)' | (grep -v -f .digestexclude 2>/dev/null || cat) | xargs -I {} sh -c 'echo "=== {} ==="; cat {}; echo'
	$(call success)

ingest:
	make digest | wl-copy
	$(call success)

decompress:
	@echo "Decompressing Kong request logs..."
	@python3 -c "import json, gzip, base64, sys; \
	for line in open('logs/kong-requests.log'): \
		try: \
			data = json.loads(line.strip()); \
			if 'request' in data and 'response' in data and data['response'].get('headers', {}).get('content-encoding') == 'gzip': \
				print(f\"Request ID: {data['request']['id']}\"); \
				print(f\"Method: {data['request']['method']} {data['request']['uri']}\"); \
				print(f\"Status: {data['response']['status']}\"); \
				print('---'); \
		except: pass"
	$(call success)

decompress-payloads:
	@python3 decompress_logs.py
	$(call success)

capture:
	@echo "Starting packet capture on WireGuard interface..."
	@if docker ps --filter "name=wireguard" --format "{{.ID}}" | grep -q .; then \
		echo "WireGuard container running, starting tcpdump..."; \
		docker exec -it wireguard tcpdump -i wg0 -A -s0 | grep -E "(penguin|POST|GET|HTTP)" || echo "Install tcpdump in WireGuard container first"; \
	else \
		echo "WireGuard container not running. Start with 'make up' first."; \
	fi

capture-file:
	@echo "Capturing packets to file..."
	@if docker ps --filter "name=wireguard" --format "{{.ID}}" | grep -q .; then \
		echo "Saving capture to logs/capture.pcap"; \
		docker exec wireguard tcpdump -i wg0 -w /tmp/capture.pcap & \
		echo "Capture running in background. Stop with 'make stop-capture'"; \
	else \
		echo "WireGuard container not running"; \
	fi

stop-capture:
	@docker exec wireguard pkill tcpdump || echo "No tcpdump processes found"
	@docker cp wireguard:/tmp/capture.pcap logs/capture.pcap 2>/dev/null || echo "No capture file found"
	$(call success)

client-build:
	@cd client && docker build -t kong-vpn-client .
	$(call success)

client-connect:
	@docker run --rm -it --privileged --net=host -v /lib/modules:/lib/modules kong-vpn-client wg-quick up /etc/wireguard/kong-vpn.conf
	$(call success)

client-disconnect:
	@docker run --rm -it --privileged --net=host -v /lib/modules:/lib/modules kong-vpn-client wg-quick down /etc/wireguard/kong-vpn.conf
	$(call success)

client-status:
	@docker run --rm --privileged --net=host kong-vpn-client wg show
	$(call success)

client-shell:
	@docker run --rm -it --privileged --net=host -v /lib/modules:/lib/modules kong-vpn-client bash
	$(call success)

.PHONY: up up-bg up-fg down kill status logs clean digest ingest decompress decompress-payloads capture capture-file stop-capture client-build client-connect client-disconnect client-status client-shell
