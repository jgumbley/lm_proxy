export COMPOSE_PROGRESS=plain

define success
	@printf "\033[32m\n%s > \033[33m%s\033[0m completed\n\033[90m{{{ %s | %s | user=%s | host=%s | procid=%s | parentproc=%s }}}\033[0m\n" "$$(echo "🛸 ⭐ ✨ 🚀 🛰️"|cut -d' ' -f$$(($$(od -An -N2 -tu2 /dev/urandom|tr -d ' ')%5+1)))" "$(@)" "$$(date +%Y-%m-%d_%H:%M:%S)" "$$(whoami)" "$$(hostname)" "$$$$" "$$(ps -o ppid= -p $$$$)";tput sgr0
endef

.DEFAULT_GOAL := up

up:
	docker-compose up
	$(call success)

down:
	docker-compose down
	$(call success)

.venv:
	uv venv .venv
	. .venv/bin/activate && uv pip install -r requirements.txt
	$(call success)

clean:
	rm -rf .venv
	$(call success)

digest:
	git ls-files | grep -E '(\.(py|md|txt|js|ts|json|tf|yml|yaml|css|hcl))|(Makefile|Dockerfile)' | grep -v -f .digestexclude | xargs -I {} sh -c 'echo "=== {} ==="; cat {}; echo'
	$(call success)

ingest:
	make digest | pbcopy
	$(call success)

.PHONY: up down clean digest ingest