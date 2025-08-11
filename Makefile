.DEFAULT_GOAL := up

up:
	@mkdir -p logs
	@docker-compose up -d

down:
	@docker-compose down

status:
	@docker ps --filter "name=kong" --format "{{.Names}} ({{.Status}})"

logs:
	@docker-compose logs -f

test: .venv/
	uv run pytest -v

.venv/: requirements.txt
	uv venv
	uv pip install -r requirements.txt

capture:
	@echo "Testing API through Kong..."
	@make test
	@echo "Copying captured logs..."
	@mkdir -p logs
	@docker-compose exec kong cat /tmp/kong-requests.log > logs/api-requests.log
	@echo "API capture complete - check logs/api-requests.log"

viewer:
	@echo "🔍 MinIO Payload Viewers:"
	@echo "  Main Console: http://localhost:9001 (minioadmin/minioadmin)"
	@echo "  Read-only Viewer: http://localhost:9002 (viewer/viewer123)"
	@docker-compose up -d s3viewer

clean:
	@docker-compose down --volumes --remove-orphans
	@docker system prune -f

wiretaps: .venv/
	uv run python minio_watch.py

wiretap: .venv/
	@if [ -z "$(filter-out $@,$(MAKECMDGOALS))" ]; then \
		echo "Usage: make wiretap <response_identifier>"; \
		exit 1; \
	fi
	@RESPONSE_ID=$(filter-out $@,$(MAKECMDGOALS)); \
	uv run python minio_watch.py $$RESPONSE_ID

summary: .venv/
	@if [ -z "$(filter-out $@,$(MAKECMDGOALS))" ]; then \
		echo "Usage: make summary <response_identifier>"; \
		exit 1; \
	fi
	@RESPONSE_ID=$(filter-out $@,$(MAKECMDGOALS)); \
	uv run python minio_watch.py --summary $$RESPONSE_ID

prove: .venv/
	uv run python minio_watch.py --get-latest-summary

expansions: .venv/
	uv run python list_expansions.py

# Dummy targets to prevent make errors for response IDs
%:
	@:

.PHONY: up down status logs clean test capture viewer wiretaps wiretap summary prove expansions
