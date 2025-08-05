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
	git ls-files | grep -E '(\.(py|md|txt|js|ts|json|tf|yml|yaml|css|hcl))|(Makefile|Dockerfile)' | grep -v -f .digestexclude | xargs -I {} sh -c 'echo "=== {} ==="; cat {}; echo'
	$(call success)

ingest:
	make digest | pbcopy
	$(call success)

.PHONY: up up-bg up-fg down kill status logs clean digest ingest