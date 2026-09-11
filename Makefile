.PHONY: doctor up down migrate api

doctor:
	@./scripts/doctor.sh

up:
	docker compose -f infra/docker-compose.yml up -d --wait

down:
	docker compose -f infra/docker-compose.yml down

migrate:
	cd backend && uv run alembic upgrade head

api:
	cd backend && uv run uvicorn fasol_api.main:app --reload --port 8000
