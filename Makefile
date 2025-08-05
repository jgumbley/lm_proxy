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

test:
	@curl -i http://localhost:27000/v1/chat/completions \
		-H "Content-Type: application/json" \
		-d '{"model":"llama","messages":[{"role":"user","content":"Hello from Kong!"}]}'

capture:
	@echo "Testing API through Kong..."
	@make test
	@echo "Copying captured logs..."
	@mkdir -p logs
	@docker-compose exec kong cat /tmp/kong-requests.log > logs/api-requests.log
	@echo "API capture complete - check logs/api-requests.log"

clean:
	@docker-compose down --volumes --remove-orphans
	@docker system prune -f

.PHONY: up down status logs clean test capture
