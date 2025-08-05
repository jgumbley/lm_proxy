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

clean:
	@docker-compose down --volumes --remove-orphans
	@docker system prune -f

.PHONY: up down status logs clean
