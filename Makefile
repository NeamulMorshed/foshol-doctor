.PHONY: doctor up down roles migrate api enrolment-code worker buckets

doctor:
	@./scripts/doctor.sh

up:
	docker compose -f infra/docker-compose.yml up -d --wait
	$(MAKE) buckets

buckets:
	curl -sf --retry 30 --retry-connrefused --retry-delay 1 -X PUT http://localhost:8333/fasol-media > /dev/null

down:
	docker compose -f infra/docker-compose.yml down

roles:
	docker compose -f infra/docker-compose.yml exec -T db psql -v ON_ERROR_STOP=1 -U fasol_owner -d fasol < infra/db/init/01-roles.sql

migrate: roles
	cd backend && uv run alembic upgrade head

api:
	cd backend && uv run uvicorn fasol_api.main:app --reload --port 8000

# Usage: make enrolment-code ORG=<organisation uuid>
enrolment-code:
	cd backend && uv run fasol-enrolment-code --organization-id $(ORG)

worker:
	cd backend && uv run arq fasol_api.worker.WorkerSettings
