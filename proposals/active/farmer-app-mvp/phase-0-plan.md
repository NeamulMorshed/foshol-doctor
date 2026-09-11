# Phase 0 — Foundations: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stand up the monorepo, toolchain, local stack, CI and frozen contracts. The phase is done when a device-side Dart client scores a case with the placeholder model through the inference contract, pushes the case events to the local backend, and the backend accepts them idempotently.

**Architecture:** One monorepo at the project root with four toolchains:
- a Dart pub workspace in `mobile/`;
- a FastAPI uv project in `backend/`;
- a content-tooling uv project in `content/`;
- schemas and fixtures in `contracts/`.

Contracts are JSON Schema files plus shared fixtures, and both the Python and Dart test suites run them. The backend ingests append-only case events into Postgres, with row-level security forced and an app role that can only SELECT and INSERT.

**Tech Stack:**
- **Mobile:** Flutter 3.41.7 / Dart 3.11.5 (fvm), `package:test`, `crypto`, `http`, `uuid`.
- **Backend:** Python 3.12, uv, FastAPI, pydantic-settings, SQLAlchemy 2 async + asyncpg, Alembic, pytest + pytest-asyncio, jsonschema, PyYAML, ruff, pip-audit.
- **Infrastructure:** Postgres 16 + PostGIS and Redis 7 (Docker Compose), GitHub Actions.

**Spec:** `proposals/active/farmer-app-mvp/plan.md` (rev 2, approved 2026-09-10). This plan implements its §12 Phase 0, and the parts of §4, §5, §8 and §9 that Phase 0 needs.

## Global Constraints

- **Flutter version:** Flutter **3.41.7**, Dart **3.11.5**, pinned in the root `.fvmrc`. Run every Flutter/Dart command through `fvm`.
- **Python:** **3.12**, managed by uv. `backend/` and `content/` are separate uv projects.
- **Vault rule:** Claude never auto-commits. Each "Commit" step is run by an engineer, or by Claude only after explicit approval in that session.
- **Vault TDD hook:** for `.py` files under `src/`, the test file must exist before the source file is written.
  - Test path: `tests/<mirrored dirs>/test_<name>.py`. For example, `src/fasol_api/sync/service.py` needs `tests/sync/test_service.py`.
  - `__init__.py` and `conftest.py` are exempt.
- **Vault secrets hook:** password-style assignments must use **quoted** values (for example `FOO_PASSWORD="local"`). Real secrets never enter the repo.
- **Commit messages:** Conventional Commits. Scopes: `app`, `domain`, `inference`, `data`, `content`, `backend`, `contracts`, `ml`, `infra`.
- **Contract JSON:** **snake_case** keys, and RFC 3339 UTC timestamps **with milliseconds** (`2026-09-10T08:00:00.000Z`).
- **Canonical payload hash:** sha256 over JSON with keys sorted recursively, no whitespace, UTF-8, and non-ASCII characters not escaped. The server only compares hashes; it never recomputes them.
- **Device-authored event types** (plan §4.2):
  `case_opened`, `context_answered`, `evidence_added`, `quality_check_failed`, `inference_recorded`, `evidence_requested`, `evidence_skipped`, `incidence_recorded`, `diagnosis_presented`, `treatment_issued`, `action_taken`, `escalation_raised`, `visit_requested`, `voice_note_attached`, `dispute_raised`, `follow_up_scheduled`, `outcome_recorded`, `case_shared`, `case_closed`, `consent_granted`, `consent_withdrawn`.
- **Ordering rule** (plan §4.2):
  1. Events with a `server_seq` come first, sorted by `server_seq`.
  2. Unsynced events follow, sorted by `device_seq`.
  3. Ties break on `event_id`.
  4. `device_time` is never used for ordering.
- **Confidence bands:** `very_sure`, `fairly_sure`, `unsure`, `dont_know`. **Abstain reasons:** `below_class_floor`, `out_of_scope`.
- **applicationId is not decided** (plan A11). Phase 0 uses `dev.fasoldoctor.farmer_app`. It **must** be replaced before the week-6 internal-track upload.

## Prerequisites (owner / engineer, before Task 1)

- [ ] Machine setup from plan §8.1 is done:
  - Docker Desktop is running.
  - `JAVA_HOME` and `ANDROID_HOME` are set in `~/.zshrc`, and `adb` is on PATH.
  - `fvm`, `gitleaks` and `pre-commit` are installed.
  - `uv python install 3.12` has run.
  - The `fd_lowend_2gb` AVD exists.
- [ ] `fvm install 3.41.7` has completed.
- [ ] The day-1 non-code items from plan §10 have started: A1, A2 (with photo consent), A6 (phones bought), A7, A15 (GitHub Team org).

## File Structure (created in Phase 0)

> **Amendment-01 rev 2:** this tree shows the layout before the amendment. Task 6b adds `mobile/packages/{fd_application,fd_ui_kit,fd_farmer_ui}/` and `mobile/tool/check_layers.dart`, and moves the backend files into `shared/infrastructure/` and `cases/domain/`. The Task 5 note gives the layered backend paths.

```
foshol-doctor/
├── .gitignore  .gitattributes  .fvmrc  .pre-commit-config.yaml  Makefile  README.md
├── scripts/doctor.sh  scripts/check-large-files.sh
├── decisions/0001-…0009-*.md                         # Task 12
├── infra/docker-compose.yml  infra/.env.example  infra/db/init/01-roles.sql
├── contracts/
│   ├── README.md
│   ├── events/v1/event-envelope.schema.json
│   ├── inference/v1/inference-result.schema.json
│   ├── sync/v1/push-request.schema.json  push-response.schema.json
│   ├── content-pack/v1/pack.schema.json  problem.schema.json  treatment.schema.json
│   ├── openapi.json                                   # exported by backend (Task 5)
│   └── fixtures/v1/{events,inference,ordering,placeholder,canonical}/…
├── backend/                                           # uv project "fasol-api"
│   ├── pyproject.toml  uv.lock  .python-version  alembic.ini
│   ├── alembic/env.py  alembic/versions/0001_case_events.py
│   ├── src/fasol_api/{__init__,settings,main,db,auth,openapi_export}.py
│   ├── src/fasol_api/sync/{__init__,schemas,service,router}.py
│   ├── src/fasol_api/cases/{__init__,ordering}.py
│   └── tests/{conftest,test_settings,test_main,test_db,test_migration,test_auth,test_openapi_export}.py
│       tests/sync/{test_schemas,test_service,test_router}.py  tests/cases/test_ordering.py
│       tests/contracts/{test_fixtures,test_canonical}.py
├── content/                                           # uv project "fasol-content"
│   ├── pyproject.toml  src/fasol_content/{__init__,validate,cli}.py
│   ├── tests/{test_validate,test_cli}.py
│   └── packs/fixture-rice/{pack.yaml,audio.lock,problems/*.yaml,treatments/*.yaml,strings/bn.yaml}
├── mobile/
│   ├── pubspec.yaml                                   # pub workspace root
│   ├── packages/fd_domain/lib/src/{events,evidence,decision}/…  test/…
│   ├── packages/fd_inference/lib/src/{diagnosis_model,placeholder_model,quality/frame_quality}.dart  test/…
│   ├── packages/fd_data/lib/src/sync/push_client.dart  test/{push_client_test,p0_exit_test}.dart
│   ├── packages/fd_content/                            # created empty (runtime lands in Phase 1)
│   └── apps/farmer_app/                               # flutter create skeleton
├── spikes/fd_spikes/                                  # throwaway spike app (Task 14)
└── .github/workflows/{ci.yml,review-gate.yml}  .github/scripts/two_approvals.sh
    .github/dependabot.yml  .github/pull_request_template.md  .github/CODEOWNERS (Task 13)
```

## Task order and parallelism

```
T1 ─┬─ T2 ── T3 ── T5 ──┐
    ├─ T4 ──────────────┼── T10 (Phase 0 exit) ── T11 ── T13
    ├─ T6 ── T7 ── T8 ──┘
    ├─ T9
    ├─ T12 (any time)
    └─ T14 (week 2, needs the phones)
```

- T4 must land before T5, T6 and T9, because they read its fixtures.
- After T4, two engineers can split the work: one takes the backend track (T2/T3/T5), the other the Dart track (T6/T7/T8).

---

### Task 1: Repository bootstrap and `make doctor`

**Files:**
- Delete: `src/`, `tests/` (empty scaffold directories)
- Create: `.gitignore`, `.gitattributes`, `Makefile`, `scripts/doctor.sh`, `scripts/check-large-files.sh`, `.pre-commit-config.yaml`, `README.md`
- Generate: `.fvmrc` (via `fvm use`)

**Interfaces:**
- Produces the Makefile targets `make doctor | up | down | migrate | api`. Later tasks and the README rely on them.

- [ ] **Step 1: Remove the empty scaffold directories and initialise git**

```bash
cd /Users/nahid/Jan/software-projects/foshol-doctor
rmdir src tests            # fails loudly if either is not empty — investigate before deleting anything
git init -b main
```

- [ ] **Step 2: Write `.gitignore`**

```gitignore
# vault noise (plan D8)
/log.md
/.obsidian/
.DS_Store
/.claude/last-session-message.txt
*.local.*

# secrets — real values live in mewvault/secrets/ and GitHub environment secrets
.env
.env.*
!.env.example
*.jks
*.keystore
key.properties
*service-account*.json

# flutter / dart
.dart_tool/
build/
.flutter-plugins
.flutter-plugins-dependencies
.fvm/
**/android/.gradle/
**/android/local.properties

# python
__pycache__/
.venv/
.pytest_cache/
.ruff_cache/

# generated / large
ml/data/
content/dist/
mobile/apps/farmer_app/assets/packs/
```

- [ ] **Step 3: Write `.gitattributes`**

```gitattributes
* text=auto eol=lf
*.png binary
*.jpg binary
*.webp binary
*.opus binary
*.tflite binary
```

- [ ] **Step 4: Verify the ignore rules**

Run:
```bash
git check-ignore log.md .obsidian/workspace.json .DS_Store infra/.env mobile/.dart_tool/x
git check-ignore infra/.env.example raw/fasol-doctor-PRD.md Project_Status.md; echo "exit=$?"
```

Expected:
- The first command prints all five paths.
- The second prints nothing and `exit=1`, meaning none of those files is ignored.

- [ ] **Step 5: Pin Flutter at the repo root**

Run: `fvm use 3.41.7`
Expected: `.fvmrc` contains `"flutter": "3.41.7"`, and `fvm flutter --version` prints `Flutter 3.41.7`.

- [ ] **Step 6: Write `scripts/doctor.sh`**

```bash
#!/usr/bin/env bash
# Checks a developer machine against plan §8.2. Exit 1 if anything is missing.
set -u
fail=0
check() {
  if eval "$2" >/dev/null 2>&1; then printf '  ok    %s\n' "$1"
  else printf '  FAIL  %s  ->  %s\n' "$1" "$3"; fail=1; fi
}
want=$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' .fvmrc)
check "fvm installed"            "command -v fvm"                                   "brew tap leoafarias/fvm && brew install fvm"
check "Flutter $want via fvm"    "fvm flutter --version | grep -q \"Flutter $want\"" "fvm install $want"
check "JDK >= 17 active"         "java -version 2>&1 | grep -Eq 'version \"(1[7-9]|[2-9][0-9])'" "export JAVA_HOME to the Android Studio JBR"
check "adb on PATH"              "command -v adb"                                   "add \$ANDROID_HOME/platform-tools to PATH"
check "Docker daemon running"    "docker info"                                      "start Docker Desktop"
check "uv installed"             "command -v uv"                                    "see https://docs.astral.sh/uv/"
check "Python 3.12 via uv"       "uv python find 3.12"                              "uv python install 3.12"
check "gitleaks installed"       "command -v gitleaks"                              "brew install gitleaks"
check "pre-commit hooks"         "test -f .git/hooks/pre-commit"                    "pre-commit install"
check "low-end AVD present"      "emulator -list-avds | grep -qx fd_lowend_2gb"     "see plan §8.1"
exit $fail
```

- [ ] **Step 7: Write the `Makefile`**

```make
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
```

- [ ] **Step 8: Run doctor**

Run: `chmod +x scripts/doctor.sh && make doctor`
Expected: every line says `ok` except `pre-commit hooks`, which Step 10 fixes. Any other FAIL is a gap in the machine setup; fix it before continuing.

- [ ] **Step 9: Write `scripts/check-large-files.sh` and `.pre-commit-config.yaml`**

```bash
#!/usr/bin/env bash
# Blocks staged files over 1 MB — binaries belong in object storage (plan §5.5).
status=0
while IFS= read -r f; do
  [ -f "$f" ] || continue
  if [ "$(wc -c < "$f")" -gt 1048576 ]; then
    echo "too large (>1 MB): $f — store it in object storage and reference it by sha256"; status=1
  fi
done < <(git diff --cached --name-only --diff-filter=AM)
exit $status
```

```yaml
repos:
  - repo: local
    hooks:
      - id: gitleaks
        name: gitleaks (staged)
        entry: gitleaks git --pre-commit --staged --redact --verbose
        language: system
        pass_filenames: false
      - id: large-files
        name: large file guard
        entry: scripts/check-large-files.sh
        language: script
        pass_filenames: false
      - id: dart-format
        name: dart format
        entry: bash -c 'cd mobile && fvm dart format --output=none --set-exit-if-changed .'
        language: system
        files: ^mobile/.*\.dart$
        pass_filenames: false
      - id: ruff-backend
        name: ruff (backend)
        entry: bash -c 'cd backend && uv run ruff check . && uv run ruff format --check .'
        language: system
        files: ^backend/.*\.py$
        pass_filenames: false
      - id: ruff-content
        name: ruff (content)
        entry: bash -c 'cd content && uv run ruff check . && uv run ruff format --check .'
        language: system
        files: ^content/.*\.py$
        pass_filenames: false
```

- [ ] **Step 10: Install and run the hooks**

Run: `chmod +x scripts/check-large-files.sh && pre-commit install && pre-commit run --all-files`

Expected:
- gitleaks and the large file guard report `Passed`.
- The dart and ruff hooks report `(no files to check)Skipped`.
- `make doctor` now shows `ok` on every line.

If gitleaks rejects `gitleaks git` as an unknown command, the installed version is older than v8.19. Run `brew upgrade gitleaks`; do not fall back to the deprecated `protect` subcommand.

- [ ] **Step 11: Write `README.md`**

```markdown
# Fasol Doctor

Offline-first crop diagnosis for smallholder rice farmers (BRAC pilot).
Source of truth: `raw/fasol-doctor-PRD.md`. Build plan: `proposals/active/farmer-app-mvp/plan.md`.

## Getting started

1. Machine setup: `proposals/active/farmer-app-mvp/plan.md` §8.1.
2. `make doctor` — every line must say `ok`.
3. `pre-commit install`
4. Backend: `make up && make migrate && make api` (API on http://localhost:8000).
5. Mobile: `cd mobile && fvm flutter pub get`.

## Layout

`mobile/` Dart workspace · `backend/` FastAPI · `content/` content packs + tooling ·
`contracts/` frozen schemas + shared fixtures · `ml/` training + evaluation gate ·
`infra/` local stack · `decisions/` ADRs · `raw/` immutable source documents.
```

- [ ] **Step 12: Commit**

```bash
git status --short          # confirm log.md, .obsidian/ and .DS_Store are absent
git add .gitignore .gitattributes .fvmrc .pre-commit-config.yaml Makefile README.md scripts/ \
        CLAUDE.md Project_Status.md raw/ wiki/ proposals/
git commit -m "chore(infra): bootstrap monorepo tooling and vault docs"
```

---

### Task 2: Backend skeleton (settings, app factory, health check)

**Files:**
- Generate: `backend/pyproject.toml`, `backend/.python-version`, `backend/uv.lock`, `backend/src/fasol_api/__init__.py` (via `uv init`)
- Create: `backend/src/fasol_api/settings.py`, `backend/src/fasol_api/main.py`, `infra/.env.example`
- Test: `backend/tests/test_settings.py`, `backend/tests/test_main.py`

**Interfaces:**
- `fasol_api.settings.Settings`: fields `env: str`, `database_url: str`, `migration_database_url: str`, `sentry_dsn: str | None`; environment prefix `FASOL_`.
- `fasol_api.settings.get_settings() -> Settings` (cached).
- `fasol_api.main.create_app(settings: Settings | None = None) -> FastAPI`, serving `GET /healthz` → `{"status": "ok"}`.
- `fasol_api.main.app`.

- [ ] **Step 1: Create the uv project and dependencies**

```bash
mkdir -p backend && cd backend
uv init --package --name fasol-api --python 3.12 .
uv add fastapi "uvicorn[standard]" pydantic-settings "sqlalchemy[asyncio]" asyncpg alembic sentry-sdk
uv add --dev pytest pytest-asyncio httpx ruff pip-audit "jsonschema[format-nongpl]"
```

Then:
- Make `src/fasol_api/__init__.py` an empty file.
- Delete the generated `[project.scripts]` table from `pyproject.toml`; it points at a hello-world `main`.

- [ ] **Step 2: Append tool configuration to `backend/pyproject.toml`**

```toml
[tool.pytest.ini_options]
asyncio_mode = "auto"
testpaths = ["tests"]
addopts = "--import-mode=importlib"
markers = ["integration: needs the local stack (make up && make migrate)"]

[tool.ruff]
line-length = 100
target-version = "py312"

[tool.ruff.lint]
select = ["E", "F", "I", "UP", "B", "ASYNC", "S"]

[tool.ruff.lint.per-file-ignores]
"tests/**" = ["S101"]
```

- [ ] **Step 3: Write the failing settings test** — `backend/tests/test_settings.py`

```python
from fasol_api.settings import Settings


def test_defaults_target_the_local_environment(monkeypatch):
    monkeypatch.delenv("FASOL_ENV", raising=False)
    assert Settings(_env_file=None).env == "local"


def test_prefixed_environment_variables_override_defaults(monkeypatch):
    monkeypatch.setenv("FASOL_ENV", "staging")
    assert Settings(_env_file=None).env == "staging"
```

- [ ] **Step 4: Run it to make sure it fails**

Run: `uv run pytest tests/test_settings.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_api.settings'`

- [ ] **Step 5: Write `backend/src/fasol_api/settings.py`**

```python
from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="FASOL_", env_file=".env", extra="ignore")

    env: str = "local"
    database_url: str = "postgresql+asyncpg://fasol_app:fasol_app_local@localhost:5432/fasol"
    migration_database_url: str = (
        "postgresql+asyncpg://fasol_owner:fasol_owner_local@localhost:5432/fasol"
    )
    sentry_dsn: str | None = None


@lru_cache
def get_settings() -> Settings:
    return Settings()
```

- [ ] **Step 6: Run the settings test**

Run: `uv run pytest tests/test_settings.py -v`
Expected: 2 passed

- [ ] **Step 7: Write the failing health-check test** — `backend/tests/test_main.py`

```python
from fastapi.testclient import TestClient

from fasol_api.main import create_app


def test_healthz_reports_ok():
    client = TestClient(create_app())
    response = client.get("/healthz")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}
```

- [ ] **Step 8: Run it to make sure it fails**

Run: `uv run pytest tests/test_main.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_api.main'`

- [ ] **Step 9: Write `backend/src/fasol_api/main.py`**

```python
import sentry_sdk
from fastapi import FastAPI

from fasol_api.settings import Settings, get_settings


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    if settings.sentry_dsn:
        sentry_sdk.init(dsn=settings.sentry_dsn, environment=settings.env)

    app = FastAPI(title="Fasol Doctor API", version="0.1.0")

    @app.get("/healthz")
    async def healthz() -> dict[str, str]:
        return {"status": "ok"}

    return app


app = create_app()
```

- [ ] **Step 10: Run the backend suite and lint**

Run: `uv run pytest -v && uv run ruff check . && uv run ruff format --check .`
Expected: 3 passed, and ruff reports no issues. If `ruff format --check` fails, run `uv run ruff format .` and check again.

- [ ] **Step 11: Write `infra/.env.example`**

The values are quoted because of the vault secrets hook. They are local-only credentials.

```bash
FASOL_ENV="local"
FASOL_DATABASE_URL="postgresql+asyncpg://fasol_app:fasol_app_local@localhost:5432/fasol"
FASOL_MIGRATION_DATABASE_URL="postgresql+asyncpg://fasol_owner:fasol_owner_local@localhost:5432/fasol"
FASOL_SENTRY_DSN=""
```

- [ ] **Step 12: Commit**

```bash
git add backend/ infra/.env.example
git commit -m "feat(backend): FastAPI skeleton with settings and health check"
```

---

### Task 3: Local stack, first migration, organisation-scoped DB session

S3-compatible storage and tusd are **not** part of Phase 0. They are added in Phase 1, after the images are verified on Apple Silicon (plan §8.3). Phase 0 needs only Postgres and Redis.

**Files:**
- Create: `infra/docker-compose.yml`, `infra/db/init/01-roles.sql`, `backend/alembic/versions/0001_case_events.py`, `backend/src/fasol_api/db.py`
- Generate + modify: `backend/alembic.ini`, `backend/alembic/env.py`
- Test: `backend/tests/conftest.py`, `backend/tests/test_migration.py`, `backend/tests/test_db.py`

**Interfaces:**
- Consumes: `Settings.database_url` (app role) and `Settings.migration_database_url` (owner role) from Task 2.
- Produces:
  - `fasol_api.db.org_session(factory: async_sessionmaker[AsyncSession], organization_id: UUID)`, an async context manager that yields one transaction scoped by RLS to that organisation;
  - `fasol_api.db.get_session_factory(request: Request) -> async_sessionmaker[AsyncSession]`, which reads `app.state.session_factory`;
  - table `cases.case_events`, with columns exactly as in Step 7. `server_seq` is an identity column, and `(device_id, device_seq)` is unique;
  - pytest fixtures `app_engine`, `owner_engine`, `session_factory`.

- [ ] **Step 1: Write `infra/docker-compose.yml`**

```yaml
name: fasol

services:
  db:
    image: postgis/postgis:16-3.4
    # Apple Silicon: runs under emulation until a native arm64 PostGIS image is verified (plan §8.3).
    platform: linux/amd64
    environment:
      POSTGRES_USER: fasol_owner
      POSTGRES_PASSWORD: "fasol_owner_local"
      POSTGRES_DB: fasol
    ports: ["5432:5432"]
    volumes:
      - db-data:/var/lib/postgresql/data
      - ./db/init:/docker-entrypoint-initdb.d:ro
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U fasol_owner -d fasol"]
      interval: 5s
      retries: 20

  redis:
    image: redis:7-alpine
    ports: ["6379:6379"]
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      retries: 20

volumes:
  db-data:
```

- [ ] **Step 2: Write `infra/db/init/01-roles.sql`**

```sql
-- Runtime role: not the table owner, so FORCE ROW LEVEL SECURITY applies to it.
CREATE ROLE fasol_app LOGIN PASSWORD 'fasol_app_local';
```

- [ ] **Step 3: Start the stack and confirm the role exists**

Run: `make up && docker compose -f infra/docker-compose.yml exec db psql -U fasol_owner -d fasol -c '\du fasol_app'`
Expected: both services report healthy, and `\du` lists `fasol_app`. The init script only runs on an empty volume. If the role is missing, run `make down && docker volume rm fasol_db-data && make up`.

- [ ] **Step 4: Initialise Alembic with the async template**

Run: `cd backend && uv run alembic init -t async alembic`
Expected: `alembic.ini` and `alembic/` (with `env.py` and `versions/`) are created.

- [ ] **Step 5: Point Alembic at the owner URL.** In `backend/alembic/env.py`, add these lines directly after `config = context.config`:

```python
from fasol_api.settings import Settings

config.set_main_option("sqlalchemy.url", Settings().migration_database_url)
```

Then run `uv run ruff check --fix . && uv run ruff format .` so the generated file passes lint.

- [ ] **Step 6: Write the shared fixtures and the failing migration test**

`backend/tests/conftest.py`:

```python
import pytest
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.settings import Settings


@pytest.fixture
async def app_engine():
    engine = create_async_engine(Settings(_env_file=None).database_url)
    yield engine
    await engine.dispose()


@pytest.fixture
async def owner_engine():
    engine = create_async_engine(Settings(_env_file=None).migration_database_url)
    yield engine
    await engine.dispose()


@pytest.fixture
def session_factory(app_engine):
    return async_sessionmaker(app_engine, expire_on_commit=False)
```

`backend/tests/test_migration.py`:

```python
import pytest
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

pytestmark = pytest.mark.integration


async def test_row_level_security_is_enabled_and_forced(owner_engine):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = 'cases.case_events'::regclass"
                )
            )
        ).one()
    assert tuple(row) == (True, True)


@pytest.mark.parametrize(
    "statement",
    [
        "UPDATE cases.case_events SET type = 'case_closed'",
        "DELETE FROM cases.case_events",
    ],
)
async def test_app_role_cannot_rewrite_history(app_engine, statement):
    async with app_engine.connect() as conn:
        with pytest.raises(DBAPIError, match="permission denied"):
            await conn.execute(text(statement))


async def test_schema_has_no_location_columns(owner_engine):
    async with owner_engine.connect() as conn:
        columns = (
            await conn.execute(
                text(
                    "SELECT column_name FROM information_schema.columns "
                    "WHERE table_schema = 'cases' AND table_name = 'case_events'"
                )
            )
        ).scalars().all()
    forbidden = {"lat", "latitude", "lon", "lng", "longitude", "gps", "boundary", "tenure"}
    assert not forbidden & set(columns)
```

- [ ] **Step 7: Run it to make sure it fails**

Run: `uv run pytest tests/test_migration.py -v`
Expected: FAIL with `relation "cases.case_events" does not exist`.

- [ ] **Step 8: Write the migration** — `backend/alembic/versions/0001_case_events.py`

```python
"""case_events: append-only event log with forced row-level security

Revision ID: 0001
Revises:
"""

from alembic import op

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute("CREATE SCHEMA cases")
    op.execute(
        """
        CREATE TABLE cases.case_events (
            event_id        uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            device_id       uuid NOT NULL,
            device_seq      bigint NOT NULL CHECK (device_seq >= 1),
            case_id         uuid NOT NULL,
            profile_id      uuid NOT NULL,
            type            text NOT NULL,
            schema_version  integer NOT NULL,
            device_time     timestamptz NOT NULL,
            content_version text NOT NULL,
            model_version   text,
            payload         jsonb NOT NULL,
            payload_sha256  char(64) NOT NULL,
            server_seq      bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
            received_at     timestamptz NOT NULL DEFAULT now(),
            UNIQUE (device_id, device_seq)
        )
        """
    )
    op.execute("CREATE INDEX case_events_case_id_idx ON cases.case_events (case_id)")
    op.execute("ALTER TABLE cases.case_events ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE cases.case_events FORCE ROW LEVEL SECURITY")
    # NULLIF: a pooled connection can carry an empty setting from an earlier transaction.
    op.execute(
        """
        CREATE POLICY org_isolation ON cases.case_events
        USING (organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid)
        WITH CHECK (organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid)
        """
    )
    op.execute("GRANT USAGE ON SCHEMA cases TO fasol_app")
    op.execute("GRANT SELECT, INSERT ON cases.case_events TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA cases CASCADE")
```

- [ ] **Step 9: Migrate and run the migration test**

Run: `uv run alembic upgrade head && uv run pytest tests/test_migration.py -v`
Expected: 4 passed (the parametrised test counts twice).

- [ ] **Step 10: Write the failing session test** — `backend/tests/test_db.py`

```python
from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.db import org_session

pytestmark = pytest.mark.integration


async def test_org_session_scopes_row_level_security_to_the_organisation(session_factory):
    org = uuid4()
    async with org_session(session_factory, org) as session:
        value = (
            await session.execute(text("SELECT current_setting('app.organization_id', true)"))
        ).scalar_one()
    assert value == str(org)


async def test_organisation_setting_ends_with_the_transaction(session_factory):
    async with org_session(session_factory, uuid4()):
        pass
    async with session_factory() as session:
        value = (
            await session.execute(text("SELECT current_setting('app.organization_id', true)"))
        ).scalar_one()
    assert value in (None, "")
```

- [ ] **Step 11: Run it to make sure it fails**

Run: `uv run pytest tests/test_db.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_api.db'`

- [ ] **Step 12: Write `backend/src/fasol_api/db.py`**

```python
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from uuid import UUID

from fastapi import Request
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker


@asynccontextmanager
async def org_session(
    factory: async_sessionmaker[AsyncSession], organization_id: UUID
) -> AsyncIterator[AsyncSession]:
    async with factory() as session, session.begin():
        await session.execute(
            text("SELECT set_config('app.organization_id', :org, true)"),
            {"org": str(organization_id)},
        )
        yield session


def get_session_factory(request: Request) -> async_sessionmaker[AsyncSession]:
    return request.app.state.session_factory
```

- [ ] **Step 13: Run the backend suite and a migration round-trip**

Run: `uv run pytest -v && uv run alembic downgrade -1 && uv run alembic upgrade head && uv run ruff check . && uv run ruff format --check .`
Expected: 9 passed; the downgrade and upgrade both succeed; ruff is clean.

- [ ] **Step 14: Commit**

```bash
git add infra/docker-compose.yml infra/db/ backend/alembic.ini backend/alembic/ \
        backend/src/fasol_api/db.py backend/tests/conftest.py backend/tests/test_migration.py backend/tests/test_db.py
git commit -m "feat(backend): append-only case_events table with forced RLS and org-scoped sessions"
```

---

### Task 4: Contracts v1 — schemas, shared fixtures, Python contract tests

These files are frozen for Phase 1+. Every later change needs CODEOWNERS review with 2 approvals (plan §4, §5.3).

**Files:**
- Create:
  - `contracts/README.md`
  - `contracts/events/v1/event-envelope.schema.json`
  - `contracts/inference/v1/inference-result.schema.json`
  - `contracts/sync/v1/push-request.schema.json`
  - `contracts/sync/v1/push-response.schema.json`
- Create fixtures under `contracts/fixtures/v1/`:
  - `events/{valid,invalid}/*.json`
  - `inference/{valid,invalid}/*.json`
  - `push-response/{valid,invalid}/*.json`
  - `ordering/merge.json`
  - `canonical/vectors.json`
- Test: `backend/tests/contracts/test_fixtures.py`, `backend/tests/contracts/test_canonical.py`

**Interfaces:**
- Produces the fixture paths that Tasks 5, 6, 7, 8 and 10 read. They are relative to the repo root:
  - `contracts/fixtures/v1/events/valid/case_opened.json`
  - `contracts/fixtures/v1/events/valid/evidence_added.json`
  - `contracts/fixtures/v1/ordering/merge.json`, shaped as `{ "cases": [ { "events": [...], "expected_order": [...] } ] }`
  - `contracts/fixtures/v1/canonical/vectors.json`, shaped as `{ "vectors": [ {payload, canonical, sha256} ] }`
  - `contracts/fixtures/v1/inference/valid/*.json`

- [ ] **Step 1: Write the failing contract tests**

`backend/tests/contracts/test_fixtures.py`:

```python
import json
from pathlib import Path

import pytest
from jsonschema import Draft202012Validator

CONTRACTS = Path(__file__).resolve().parents[3] / "contracts"
FIXTURES = CONTRACTS / "fixtures" / "v1"
SCHEMAS = {
    "events": CONTRACTS / "events/v1/event-envelope.schema.json",
    "inference": CONTRACTS / "inference/v1/inference-result.schema.json",
    "push-response": CONTRACTS / "sync/v1/push-response.schema.json",
}


def _validator(path: Path) -> Draft202012Validator:
    schema = json.loads(path.read_text())
    Draft202012Validator.check_schema(schema)
    return Draft202012Validator(schema, format_checker=Draft202012Validator.FORMAT_CHECKER)


def _cases(validity: str) -> list[tuple[str, Path]]:
    return [
        (kind, p) for kind in SCHEMAS for p in sorted((FIXTURES / kind / validity).glob("*.json"))
    ]


def test_every_schema_has_valid_and_invalid_fixtures():
    for kind in SCHEMAS:
        assert list((FIXTURES / kind / "valid").glob("*.json")), f"{kind}: no valid fixtures"
        assert list((FIXTURES / kind / "invalid").glob("*.json")), f"{kind}: no invalid fixtures"


def test_push_request_schema_is_well_formed():
    _validator(CONTRACTS / "sync/v1/push-request.schema.json")


@pytest.mark.parametrize(("kind", "path"), _cases("valid"), ids=lambda v: getattr(v, "name", v))
def test_valid_fixture_passes_its_schema(kind, path):
    errors = list(_validator(SCHEMAS[kind]).iter_errors(json.loads(path.read_text())))
    assert not errors, errors[0].message


@pytest.mark.parametrize(("kind", "path"), _cases("invalid"), ids=lambda v: getattr(v, "name", v))
def test_invalid_fixture_is_rejected_by_its_schema(kind, path):
    assert list(_validator(SCHEMAS[kind]).iter_errors(json.loads(path.read_text())))
```

`backend/tests/contracts/test_canonical.py`:

```python
import hashlib
import json
from pathlib import Path

import pytest

FIXTURES = Path(__file__).resolve().parents[3] / "contracts" / "fixtures" / "v1"
VECTORS = json.loads((FIXTURES / "canonical" / "vectors.json").read_text())["vectors"]


def canonical(payload: dict) -> str:
    return json.dumps(payload, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


@pytest.mark.parametrize("vector", VECTORS, ids=lambda v: v["canonical"])
def test_canonical_form_and_hash(vector):
    text = canonical(vector["payload"])
    assert text == vector["canonical"]
    assert hashlib.sha256(text.encode()).hexdigest() == vector["sha256"]


@pytest.mark.parametrize(
    "path", sorted((FIXTURES / "events" / "valid").glob("*.json")), ids=lambda p: p.name
)
def test_valid_event_fixtures_carry_their_canonical_payload_hash(path):
    event = json.loads(path.read_text())
    digest = hashlib.sha256(canonical(event["payload"]).encode()).hexdigest()
    assert digest == event["payload_sha256"]
```

- [ ] **Step 2: Run them to make sure they fail**

Run: `cd backend && uv run pytest tests/contracts -v`
Expected: collection ERROR with `FileNotFoundError: ... contracts/fixtures/v1/canonical/vectors.json`

- [ ] **Step 3: Write `contracts/README.md`**

```markdown
# Contracts v1

Frozen interfaces shared by the Flutter app, the backend and the content tooling.
Both the Dart and Python test suites run the fixtures in `fixtures/v1/`.

- A **breaking** change (removing or renaming a field, tightening a type) creates a new `v2/` folder.
  `v1/` stays until every client has migrated.
- An **additive** change (new optional field, new event type) is a minor version and must not
  break any existing fixture.
- Changes need CODEOWNERS review with two approvals.
- Timestamps: RFC 3339 UTC with milliseconds. Keys: snake_case.
- `payload_sha256`: sha256 over canonical JSON (keys sorted recursively, no whitespace, UTF-8,
  non-ASCII unescaped). The server compares hashes and never recomputes them.
- `openapi.json` is generated by the backend (`uv run fasol-openapi`). Do not edit it by hand.
```

- [ ] **Step 4: Write `contracts/events/v1/event-envelope.schema.json`**

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:event-envelope",
  "title": "Device-authored CaseEvent envelope, v1",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "event_id", "case_id", "profile_id", "organization_id", "device_id", "device_seq",
    "type", "schema_version", "device_time", "content_version", "payload", "payload_sha256"
  ],
  "properties": {
    "event_id": { "type": "string", "format": "uuid" },
    "case_id": { "type": "string", "format": "uuid" },
    "profile_id": { "type": "string", "format": "uuid" },
    "organization_id": { "type": "string", "format": "uuid" },
    "device_id": { "type": "string", "format": "uuid" },
    "device_seq": { "type": "integer", "minimum": 1 },
    "type": {
      "enum": [
        "case_opened", "context_answered", "evidence_added", "quality_check_failed",
        "inference_recorded", "evidence_requested", "evidence_skipped", "incidence_recorded",
        "diagnosis_presented", "treatment_issued", "action_taken", "escalation_raised",
        "visit_requested", "voice_note_attached", "dispute_raised", "follow_up_scheduled",
        "outcome_recorded", "case_shared", "case_closed", "consent_granted", "consent_withdrawn"
      ]
    },
    "schema_version": { "const": 1 },
    "device_time": { "type": "string", "format": "date-time" },
    "content_version": { "type": "string", "pattern": "^[a-z0-9-]+@[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "model_version": { "type": "string", "minLength": 1 },
    "payload": { "type": "object" },
    "payload_sha256": { "type": "string", "pattern": "^[0-9a-f]{64}$" }
  }
}
```

- [ ] **Step 5: Write `contracts/inference/v1/inference-result.schema.json`**

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:inference:v1:inference-result",
  "title": "InferenceResult (PRD §10.3 contract, produced per case by DecisionPolicy), v1",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "contract_version", "model_version", "content_version", "candidates", "band",
    "abstain", "abstain_reason", "observed_signs", "evidence_count"
  ],
  "properties": {
    "contract_version": { "const": "1.0.0" },
    "model_version": { "type": "string", "minLength": 1 },
    "content_version": { "type": "string", "pattern": "^[a-z0-9-]+@[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "candidates": {
      "type": "array",
      "minItems": 1,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["problem_id", "score"],
        "properties": {
          "problem_id": { "type": "string", "pattern": "^[a-z_]+$" },
          "score": { "type": "number", "minimum": 0, "maximum": 1 }
        }
      }
    },
    "band": { "enum": ["very_sure", "fairly_sure", "unsure", "dont_know"] },
    "abstain": { "type": "boolean" },
    "abstain_reason": { "enum": ["below_class_floor", "out_of_scope", null] },
    "observed_signs": { "type": "array", "items": { "type": "string" } },
    "evidence_count": { "type": "integer", "minimum": 1 }
  },
  "if": { "properties": { "abstain": { "const": true } } },
  "then": {
    "properties": {
      "band": { "const": "dont_know" },
      "abstain_reason": { "enum": ["below_class_floor", "out_of_scope"] }
    }
  },
  "else": {
    "properties": {
      "band": { "enum": ["very_sure", "fairly_sure", "unsure"] },
      "abstain_reason": { "const": null }
    }
  }
}
```

- [ ] **Step 6: Write the sync schemas**

`contracts/sync/v1/push-request.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:sync:v1:push-request",
  "title": "POST /v1/sync/push request, v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["device_id", "events"],
  "properties": {
    "device_id": { "type": "string", "format": "uuid" },
    "events": {
      "type": "array",
      "minItems": 1,
      "maxItems": 200,
      "items": {
        "type": "object",
        "description": "Each item must validate against events/v1/event-envelope.schema.json."
      }
    }
  }
}
```

`contracts/sync/v1/push-response.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:sync:v1:push-response",
  "title": "POST /v1/sync/push response, v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["accepted", "rejected"],
  "properties": {
    "accepted": {
      "type": "array",
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["event_id", "server_seq", "duplicate"],
        "properties": {
          "event_id": { "type": "string", "format": "uuid" },
          "server_seq": { "type": "integer", "minimum": 1 },
          "duplicate": { "type": "boolean" }
        }
      }
    },
    "rejected": {
      "type": "array",
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["event_id", "reason", "retryable"],
        "properties": {
          "event_id": { "type": "string", "format": "uuid" },
          "reason": { "enum": ["conflict", "seq_conflict", "forbidden", "invalid"] },
          "retryable": { "type": "boolean" }
        }
      }
    }
  }
}
```

- [ ] **Step 7: Write the event fixtures**

`contracts/fixtures/v1/events/valid/case_opened.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000001",
  "case_id": "01920000-0000-7000-8000-0000000000c1",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 1,
  "type": "case_opened",
  "schema_version": 1,
  "device_time": "2026-09-10T08:00:00.000Z",
  "content_version": "fixture-rice@0.1.0",
  "payload": { "crop_id": "rice", "union_id": "fixture-union" },
  "payload_sha256": "baf27153e160b346a8f97d85aefc093c7da298ac00feccd98a090bc8e8f3b9f2"
}
```

`contracts/fixtures/v1/events/valid/evidence_added.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000002",
  "case_id": "01920000-0000-7000-8000-0000000000c1",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 2,
  "type": "evidence_added",
  "schema_version": 1,
  "device_time": "2026-09-10T08:00:05.000Z",
  "content_version": "fixture-rice@0.1.0",
  "model_version": "placeholder-0.1.0",
  "payload": { "evidence_type": "leaf_closeup" },
  "payload_sha256": "9742811d627a25494c659e56a889aaddbbe3c08761854e812e9c4b4bce703ca1"
}
```

Each invalid fixture is `case_opened.json` with exactly one change:

| File | Change |
|---|---|
| `invalid/missing_device_seq.json` | the `device_seq` key removed |
| `invalid/naive_device_time.json` | `"device_time": "2026-09-10T08:00:00"` (no offset) |
| `invalid/unknown_type.json` | `"type": "case_teleported"` |

- [ ] **Step 8: Write the inference fixtures**

`contracts/fixtures/v1/inference/valid/confident.json`:

```json
{
  "contract_version": "1.0.0",
  "model_version": "placeholder-0.1.0",
  "content_version": "fixture-rice@0.1.0",
  "candidates": [
    { "problem_id": "bacterial_leaf_blight", "score": 0.9 },
    { "problem_id": "brown_spot", "score": 0.05 },
    { "problem_id": "tungro", "score": 0.03 },
    { "problem_id": "healthy", "score": 0.01 },
    { "problem_id": "not_rice_leaf", "score": 0.01 }
  ],
  "band": "very_sure",
  "abstain": false,
  "abstain_reason": null,
  "observed_signs": [],
  "evidence_count": 1
}
```

The other fixtures are `confident.json` with these changes:

| File | Change |
|---|---|
| `valid/abstain_below_floor.json` | candidates `bacterial_leaf_blight 0.4, brown_spot 0.35, tungro 0.15, healthy 0.05, not_rice_leaf 0.05`; `"band": "dont_know"`, `"abstain": true`, `"abstain_reason": "below_class_floor"` |
| `valid/out_of_scope.json` | candidates `not_rice_leaf 0.7, bacterial_leaf_blight 0.1, brown_spot 0.1, tungro 0.05, healthy 0.05`; `"band": "dont_know"`, `"abstain": true`, `"abstain_reason": "out_of_scope"` |
| `invalid/abstain_with_confident_band.json` | `"abstain": true`, `"abstain_reason": "below_class_floor"`, band left as `very_sure` |
| `invalid/score_above_one.json` | first candidate `"score": 1.2` |

- [ ] **Step 9: Write the push-response, ordering and canonical fixtures**

`contracts/fixtures/v1/push-response/valid/mixed.json`:

```json
{
  "accepted": [
    { "event_id": "01920000-0000-7000-8000-000000000001", "server_seq": 41, "duplicate": false },
    { "event_id": "01920000-0000-7000-8000-000000000002", "server_seq": 17, "duplicate": true }
  ],
  "rejected": [
    { "event_id": "01920000-0000-7000-8000-000000000003", "reason": "conflict", "retryable": false }
  ]
}
```

`contracts/fixtures/v1/push-response/invalid/unknown_reason.json` is `mixed.json` with the rejection's `"reason": "server_sad"`.

`contracts/fixtures/v1/ordering/merge.json`:

```json
{
  "description": "Synced events order by server_seq; unsynced events follow by device_seq; ties break on event_id; device_time is never used.",
  "cases": [
    {
      "events": [
        { "event_id": "01920000-0000-7000-8000-000000000013", "device_seq": 3, "server_seq": null, "device_time": "2026-09-01T08:00:00.000Z" },
        { "event_id": "01920000-0000-7000-8000-000000000011", "device_seq": 1, "server_seq": 10, "device_time": "2026-09-12T08:00:00.000Z" },
        { "event_id": "01920000-0000-7000-8000-0000000000e1", "device_seq": null, "server_seq": 12, "device_time": null },
        { "event_id": "01920000-0000-7000-8000-000000000012", "device_seq": 2, "server_seq": 11, "device_time": "2026-08-30T08:00:00.000Z" },
        { "event_id": "01920000-0000-7000-8000-000000000014", "device_seq": 4, "server_seq": null, "device_time": "2026-08-01T08:00:00.000Z" }
      ],
      "expected_order": [
        "01920000-0000-7000-8000-000000000011",
        "01920000-0000-7000-8000-000000000012",
        "01920000-0000-7000-8000-0000000000e1",
        "01920000-0000-7000-8000-000000000013",
        "01920000-0000-7000-8000-000000000014"
      ]
    }
  ]
}
```

`contracts/fixtures/v1/canonical/vectors.json`:

```json
{
  "description": "sha256 over canonical JSON: keys sorted recursively, no insignificant whitespace, UTF-8, non-ASCII unescaped.",
  "vectors": [
    {
      "payload": { "union_id": "fixture-union", "crop_id": "rice" },
      "canonical": "{\"crop_id\":\"rice\",\"union_id\":\"fixture-union\"}",
      "sha256": "baf27153e160b346a8f97d85aefc093c7da298ac00feccd98a090bc8e8f3b9f2"
    },
    {
      "payload": { "evidence_type": "leaf_closeup" },
      "canonical": "{\"evidence_type\":\"leaf_closeup\"}",
      "sha256": "9742811d627a25494c659e56a889aaddbbe3c08761854e812e9c4b4bce703ca1"
    }
  ]
}
```

- [ ] **Step 10: Run the contract tests**

Run: `uv run pytest tests/contracts -v`
Expected: 18 passed:
- 2 structural tests;
- 6 valid fixtures;
- 6 invalid fixtures;
- 2 canonical vectors;
- 2 event hash checks.

- [ ] **Step 11: Commit**

```bash
git add contracts/ backend/tests/contracts/
git commit -m "feat(contracts): freeze v1 event envelope, inference result and sync schemas with shared fixtures"
```

---

### Task 5: Backend `POST /v1/sync/push` — idempotent ingest

> **Amendment-01 rev 2 (approved 2026-09-10) changes this task.** The ingest rules and their tests stay as written below. Four things change:
> - **Layout.** Files land in `cases/{domain,application,infrastructure,api}/` instead of `sync/`. `auth.py` becomes `identity/api/device_context.py`. Identifiers become `NewType`s over `UUID` in `shared/domain/ids.py`. Settings and the DB session are imported from `fasol_api.shared.infrastructure.{settings,db}`, where Task 6b moved them.
> - **Use case.** `ingest` becomes an application-layer use case behind a `UnitOfWork` port. Add use-case tests against in-memory fakes next to the Postgres tests.
> - **Outbox (amendment §4.3).** The same transaction writes integration events to a new `messaging.outbox` table. The table has forced RLS on `organization_id`. A dispatcher runs as a `fasol_worker` role with its own RLS policy on the outbox, and a test subscriber proves delivery. Delivery is at least once, and subscribers are idempotent on the outbox `id`.
> - **Checks.** `uv run lint-imports` must stay green. Add `fasol_api.identity` to the rich-module `containers` and to the `shared` forbidden list in `pyproject.toml`.
>
> The interface names below keep their meaning. Update their module paths when executing.
>
> **Status (2026-09-10): Steps 1–21 done and verified on branch `feat/t5-sync-push`; not committed (Step 22 waits for the owner).** How the amended layout came out:
> - **`DeviceContext`** lives in `shared/domain/principal.py`, not in `identity`. The cases use case receives it, and an application layer must not import another module's `api`. `identity/api/device_context.py` holds the FastAPI dependency, and `cases/api/sync_router.py` imports it. That is the one crossing from `cases` into `identity`.
> - **Ingest.** `ingest` is now `IngestEvents` in `cases/application/ingest_events.py`. It sits behind the `UnitOfWork` and `CaseEventRepository` ports in `cases/application/ports.py`. `SqlUnitOfWork` and `SqlCaseEventRepository` hold Step 11's SQL. The schemas and router live in `cases/api/`, and `main.py` wires the use case.
> - **Outbox.** Migration `0002_outbox.py` adds `messaging.outbox` with forced row-level security:
>   - `fasol_app` may only insert rows for its own organisation, and can't read the table;
>   - `fasol_worker` reads every row and marks it dispatched.
>
>   Each newly accepted event writes one `cases.event_accepted` row in the same transaction, carrying identifiers, type and `server_seq` only. `dispatch_pending` in `shared/messaging/dispatcher.py` delivers rows in id order, one transaction per row, at least once.
> - **`arq` isn't added yet.** The arq job that calls `dispatch_pending` arrives with the worker process in Phase 1.
> - **Roles.** `infra/db/init/01-roles.sql` is now idempotent and adds `fasol_worker`. `make migrate` runs the new `make roles` first, so an existing local database gets the role without a reset.
> - **Results.**
>   - 86 backend tests pass: 29 from before and 57 new. The new ones include use-case tests against in-memory fakes, outbox and dispatcher integration tests, and the plan's service and router tests run through the real adapters.
>   - `ruff` is clean, and `lint-imports` keeps all 3 contracts with `identity` added.
>   - The Alembic round trip works: downgrade one step, then upgrade.
>   - `contracts/openapi.json` is generated.

**Files:**
- Create:
  - `backend/src/fasol_api/auth.py`
  - `backend/src/fasol_api/sync/__init__.py` (empty)
  - `backend/src/fasol_api/sync/schemas.py`
  - `backend/src/fasol_api/sync/service.py`
  - `backend/src/fasol_api/sync/router.py`
  - `backend/src/fasol_api/openapi_export.py`
  - `contracts/openapi.json` (generated)
- Modify: `backend/src/fasol_api/main.py`, `backend/pyproject.toml` (`[project.scripts]`)
- Test: `backend/tests/test_auth.py`, `backend/tests/sync/test_schemas.py`, `backend/tests/sync/test_service.py`, `backend/tests/sync/test_router.py`, `backend/tests/test_openapi_export.py`

**Interfaces:**
- Consumes (Task 3): `org_session`, `get_session_factory`, the `cases.case_events` table, and the `session_factory` fixture. Also the Task 4 fixtures.
- Produces:
  - `fasol_api.auth.DeviceContext(device_id: UUID, organization_id: UUID)`, a frozen dataclass.
  - `fasol_api.auth.device_context(...) -> DeviceContext`, a FastAPI dependency.
    - It is **local-only**: when `settings.env != "local"` it returns 401.
    - It reads the headers `X-Dev-Device-Id` and `X-Dev-Org-Id`.
    - Device enrolment replaces it in Phase 1 (plan §4.3).
  - `fasol_api.sync.schemas`: `EventEnvelope`, `PushRequest`, `Accepted`, `Rejected`, `PushResponse`. Fields mirror `contracts/*/v1` exactly.
  - `fasol_api.sync.service.ingest(session: AsyncSession, ctx: DeviceContext, events: list[EventEnvelope]) -> PushResponse`.
  - `POST /v1/sync/push`: body `PushRequest`, response `PushResponse`. A body `device_id` that differs from the authenticated device gets 403. Whole-batch validation errors get 422. Per-record `invalid` classification arrives in Phase 1, together with the outbox dead-letter.
  - CLI `uv run fasol-openapi`, which writes the OpenAPI JSON to stdout.

**Ingest rules (tested below):**

| Situation | Result |
|---|---|
| New event | `accepted`, `duplicate: false`, new `server_seq` |
| Same `event_id` **and** same `payload_sha256` | `accepted`, `duplicate: true`, **original** `server_seq` |
| Same `event_id`, different hash | `rejected`, `reason: conflict`, `retryable: false` |
| New `event_id` reusing a `(device_id, device_seq)` pair | `rejected`, `reason: seq_conflict`, `retryable: false` |
| `organization_id` or `device_id` differs from the authenticated context | `rejected`, `reason: forbidden`, `retryable: false` |

- [ ] **Step 1: Write the failing auth test** — `backend/tests/test_auth.py`

```python
from typing import Annotated
from uuid import uuid4

from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

from fasol_api.auth import DeviceContext, device_context
from fasol_api.settings import Settings, get_settings


def _client(env: str) -> TestClient:
    app = FastAPI()

    @app.get("/who")
    def who(ctx: Annotated[DeviceContext, Depends(device_context)]) -> dict[str, str]:
        return {"device": str(ctx.device_id), "org": str(ctx.organization_id)}

    app.dependency_overrides[get_settings] = lambda: Settings(_env_file=None, env=env)
    return TestClient(app)


def test_local_environment_accepts_dev_headers():
    device, org = uuid4(), uuid4()
    headers = {"X-Dev-Device-Id": str(device), "X-Dev-Org-Id": str(org)}
    response = _client("local").get("/who", headers=headers)
    assert response.status_code == 200
    assert response.json() == {"device": str(device), "org": str(org)}


def test_missing_dev_headers_are_unauthorised():
    assert _client("local").get("/who").status_code == 401


def test_non_local_environment_refuses_dev_headers():
    headers = {"X-Dev-Device-Id": str(uuid4()), "X-Dev-Org-Id": str(uuid4())}
    assert _client("staging").get("/who", headers=headers).status_code == 401
```

- [ ] **Step 2: Run it to make sure it fails**

Run: `cd backend && uv run pytest tests/test_auth.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_api.auth'`

- [ ] **Step 3: Write `backend/src/fasol_api/auth.py`**

```python
from dataclasses import dataclass
from typing import Annotated
from uuid import UUID

from fastapi import Depends, Header, HTTPException, status

from fasol_api.settings import Settings, get_settings


@dataclass(frozen=True)
class DeviceContext:
    device_id: UUID
    organization_id: UUID


def device_context(
    settings: Annotated[Settings, Depends(get_settings)],
    x_dev_device_id: Annotated[UUID | None, Header()] = None,
    x_dev_org_id: Annotated[UUID | None, Header()] = None,
) -> DeviceContext:
    # Local-only stand-in until device enrolment lands in Phase 1 (plan §4.3, §6.1).
    if settings.env != "local":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "device enrolment required")
    if x_dev_device_id is None or x_dev_org_id is None:
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED, "missing X-Dev-Device-Id or X-Dev-Org-Id"
        )
    return DeviceContext(device_id=x_dev_device_id, organization_id=x_dev_org_id)
```

- [ ] **Step 4: Run the auth test**

Run: `uv run pytest tests/test_auth.py -v`
Expected: 3 passed

- [ ] **Step 5: Write the failing schema test** — `backend/tests/sync/test_schemas.py`

```python
import json
from pathlib import Path
from uuid import uuid4

import pytest
from pydantic import ValidationError

from fasol_api.sync.schemas import EventEnvelope, PushRequest

EVENTS = Path(__file__).resolve().parents[3] / "contracts" / "fixtures" / "v1" / "events"


@pytest.mark.parametrize("path", sorted((EVENTS / "valid").glob("*.json")), ids=lambda p: p.name)
def test_contract_valid_events_parse(path):
    EventEnvelope.model_validate_json(path.read_text())


@pytest.mark.parametrize("path", sorted((EVENTS / "invalid").glob("*.json")), ids=lambda p: p.name)
def test_contract_invalid_events_are_rejected(path):
    with pytest.raises(ValidationError):
        EventEnvelope.model_validate_json(path.read_text())


def _event() -> dict:
    return json.loads((EVENTS / "valid" / "case_opened.json").read_text())


def test_push_request_rejects_an_empty_batch():
    with pytest.raises(ValidationError):
        PushRequest.model_validate({"device_id": str(uuid4()), "events": []})


def test_push_request_rejects_more_than_200_events():
    with pytest.raises(ValidationError):
        PushRequest.model_validate({"device_id": str(uuid4()), "events": [_event()] * 201})
```

- [ ] **Step 6: Run it to make sure it fails**

Run: `uv run pytest tests/sync/test_schemas.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_api.sync'`

- [ ] **Step 7: Create `backend/src/fasol_api/sync/__init__.py` (empty) and write `backend/src/fasol_api/sync/schemas.py`**

```python
from typing import Any, Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field

DeviceEventType = Literal[
    "case_opened", "context_answered", "evidence_added", "quality_check_failed",
    "inference_recorded", "evidence_requested", "evidence_skipped", "incidence_recorded",
    "diagnosis_presented", "treatment_issued", "action_taken", "escalation_raised",
    "visit_requested", "voice_note_attached", "dispute_raised", "follow_up_scheduled",
    "outcome_recorded", "case_shared", "case_closed", "consent_granted", "consent_withdrawn",
]


class EventEnvelope(BaseModel):
    model_config = ConfigDict(extra="forbid")

    event_id: UUID
    case_id: UUID
    profile_id: UUID
    organization_id: UUID
    device_id: UUID
    device_seq: int = Field(ge=1)
    type: DeviceEventType
    schema_version: Literal[1]
    device_time: AwareDatetime
    content_version: str = Field(pattern=r"^[a-z0-9-]+@[0-9]+\.[0-9]+\.[0-9]+$")
    model_version: str | None = Field(default=None, min_length=1)
    payload: dict[str, Any]
    payload_sha256: str = Field(pattern=r"^[0-9a-f]{64}$")


class PushRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    device_id: UUID
    events: list[EventEnvelope] = Field(min_length=1, max_length=200)


class Accepted(BaseModel):
    event_id: UUID
    server_seq: int
    duplicate: bool


class Rejected(BaseModel):
    event_id: UUID
    reason: Literal["conflict", "seq_conflict", "forbidden", "invalid"]
    retryable: bool


class PushResponse(BaseModel):
    accepted: list[Accepted] = Field(default_factory=list)
    rejected: list[Rejected] = Field(default_factory=list)
```

- [ ] **Step 8: Run the schema test**

Run: `uv run pytest tests/sync/test_schemas.py -v`
Expected: 7 passed (2 valid, 3 invalid, 2 batch-size)

- [ ] **Step 9: Write the failing ingest test** — `backend/tests/sync/test_service.py`

```python
from datetime import UTC, datetime
from uuid import UUID, uuid4

import pytest
from sqlalchemy import text

from fasol_api.auth import DeviceContext
from fasol_api.db import org_session
from fasol_api.sync.schemas import EventEnvelope
from fasol_api.sync.service import ingest

pytestmark = pytest.mark.integration


@pytest.fixture
def ctx() -> DeviceContext:
    return DeviceContext(device_id=uuid4(), organization_id=uuid4())


def make_event(ctx: DeviceContext, seq: int, *, sha: str = "a" * 64, org: UUID | None = None):
    return EventEnvelope(
        event_id=uuid4(),
        case_id=uuid4(),
        profile_id=uuid4(),
        organization_id=org or ctx.organization_id,
        device_id=ctx.device_id,
        device_seq=seq,
        type="case_opened",
        schema_version=1,
        device_time=datetime.now(UTC),
        content_version="fixture-rice@0.1.0",
        payload={"crop_id": "rice"},
        payload_sha256=sha,
    )


async def push(factory, ctx, events):
    async with org_session(factory, ctx.organization_id) as session:
        return await ingest(session, ctx, events)


async def test_new_events_are_accepted_with_increasing_server_seq(session_factory, ctx):
    result = await push(session_factory, ctx, [make_event(ctx, 1), make_event(ctx, 2)])
    assert not result.rejected
    assert [a.duplicate for a in result.accepted] == [False, False]
    assert result.accepted[0].server_seq < result.accepted[1].server_seq


async def test_repushing_the_same_event_is_idempotent(session_factory, ctx):
    event = make_event(ctx, 1)
    first = await push(session_factory, ctx, [event])
    second = await push(session_factory, ctx, [event])
    assert second.accepted[0].duplicate is True
    assert second.accepted[0].server_seq == first.accepted[0].server_seq


async def test_same_id_with_a_different_payload_is_a_permanent_conflict(session_factory, ctx):
    event = make_event(ctx, 1)
    await push(session_factory, ctx, [event])
    changed = event.model_copy(update={"payload_sha256": "b" * 64})
    result = await push(session_factory, ctx, [changed])
    assert (result.rejected[0].reason, result.rejected[0].retryable) == ("conflict", False)


async def test_reusing_a_device_seq_is_rejected(session_factory, ctx):
    await push(session_factory, ctx, [make_event(ctx, 1)])
    result = await push(session_factory, ctx, [make_event(ctx, 1)])
    assert result.rejected[0].reason == "seq_conflict"


async def test_event_for_another_organisation_is_forbidden(session_factory, ctx):
    result = await push(session_factory, ctx, [make_event(ctx, 1, org=uuid4())])
    assert result.rejected[0].reason == "forbidden"


async def test_row_level_security_hides_other_organisations(session_factory, ctx):
    await push(session_factory, ctx, [make_event(ctx, 1)])
    async with org_session(session_factory, uuid4()) as session:
        count = (
            await session.execute(
                text("SELECT count(*) FROM cases.case_events WHERE device_id = :d"),
                {"d": ctx.device_id},
            )
        ).scalar_one()
    assert count == 0
```

- [ ] **Step 10: Run it to make sure it fails**

Run: `uv run pytest tests/sync/test_service.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_api.sync.service'`

- [ ] **Step 11: Write `backend/src/fasol_api/sync/service.py`**

```python
import json

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from fasol_api.auth import DeviceContext
from fasol_api.sync.schemas import Accepted, EventEnvelope, PushResponse, Rejected

_INSERT = text(
    """
    INSERT INTO cases.case_events (
        event_id, organization_id, device_id, device_seq, case_id, profile_id, type,
        schema_version, device_time, content_version, model_version, payload, payload_sha256
    ) VALUES (
        :event_id, :organization_id, :device_id, :device_seq, :case_id, :profile_id, :type,
        :schema_version, :device_time, :content_version, :model_version,
        CAST(:payload AS jsonb), :payload_sha256
    )
    ON CONFLICT DO NOTHING
    RETURNING server_seq
    """
)
_EXISTING = text(
    "SELECT payload_sha256, server_seq FROM cases.case_events WHERE event_id = :event_id"
)


async def ingest(
    session: AsyncSession, ctx: DeviceContext, events: list[EventEnvelope]
) -> PushResponse:
    response = PushResponse()
    for event in events:
        if event.organization_id != ctx.organization_id or event.device_id != ctx.device_id:
            response.rejected.append(
                Rejected(event_id=event.event_id, reason="forbidden", retryable=False)
            )
            continue

        params = event.model_dump(exclude={"payload"}) | {"payload": json.dumps(event.payload)}
        server_seq = (await session.execute(_INSERT, params)).scalar_one_or_none()
        if server_seq is not None:
            response.accepted.append(
                Accepted(event_id=event.event_id, server_seq=server_seq, duplicate=False)
            )
            continue

        existing = (await session.execute(_EXISTING, {"event_id": event.event_id})).one_or_none()
        if existing is None:
            response.rejected.append(
                Rejected(event_id=event.event_id, reason="seq_conflict", retryable=False)
            )
        elif existing.payload_sha256 == event.payload_sha256:
            response.accepted.append(
                Accepted(event_id=event.event_id, server_seq=existing.server_seq, duplicate=True)
            )
        else:
            response.rejected.append(
                Rejected(event_id=event.event_id, reason="conflict", retryable=False)
            )
    return response
```

- [ ] **Step 12: Run the ingest test**

Run: `uv run pytest tests/sync/test_service.py -v`
Expected: 6 passed

- [ ] **Step 13: Write the failing router test** — `backend/tests/sync/test_router.py`

```python
import json
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from jsonschema import Draft202012Validator

from fasol_api.main import create_app

pytestmark = pytest.mark.integration

CONTRACTS = Path(__file__).resolve().parents[3] / "contracts"
EVENT = json.loads((CONTRACTS / "fixtures/v1/events/valid/case_opened.json").read_text())
RESPONSE_SCHEMA = json.loads((CONTRACTS / "sync/v1/push-response.schema.json").read_text())


def _event_for(device, org) -> dict:
    return EVENT | {"event_id": str(uuid4()), "device_id": str(device), "organization_id": str(org)}


def _headers(device, org) -> dict[str, str]:
    return {"X-Dev-Device-Id": str(device), "X-Dev-Org-Id": str(org)}


def test_push_accepts_a_contract_event_and_answers_in_contract_shape():
    device, org = uuid4(), uuid4()
    with TestClient(create_app()) as client:
        response = client.post(
            "/v1/sync/push",
            json={"device_id": str(device), "events": [_event_for(device, org)]},
            headers=_headers(device, org),
        )
    assert response.status_code == 200
    Draft202012Validator(RESPONSE_SCHEMA).validate(response.json())
    assert response.json()["accepted"][0]["duplicate"] is False


def test_body_device_must_match_the_authenticated_device():
    device, org = uuid4(), uuid4()
    with TestClient(create_app()) as client:
        response = client.post(
            "/v1/sync/push",
            json={"device_id": str(uuid4()), "events": [_event_for(device, org)]},
            headers=_headers(device, org),
        )
    assert response.status_code == 403


def test_push_without_device_headers_is_unauthorised():
    with TestClient(create_app()) as client:
        response = client.post("/v1/sync/push", json={"device_id": str(uuid4()), "events": [EVENT]})
    assert response.status_code == 401
```

- [ ] **Step 14: Run it to make sure it fails**

Run: `uv run pytest tests/sync/test_router.py -v`
Expected: FAIL. The first two tests get `404 != 200` / `404 != 403` because the route isn't mounted yet, and the third gets `404 != 401`.

- [ ] **Step 15: Write `backend/src/fasol_api/sync/router.py`**

```python
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.auth import DeviceContext, device_context
from fasol_api.db import get_session_factory, org_session
from fasol_api.sync.schemas import PushRequest, PushResponse
from fasol_api.sync.service import ingest

router = APIRouter(prefix="/v1/sync", tags=["sync"])


@router.post("/push", response_model=PushResponse)
async def push(
    body: PushRequest,
    ctx: Annotated[DeviceContext, Depends(device_context)],
    factory: Annotated[async_sessionmaker[AsyncSession], Depends(get_session_factory)],
) -> PushResponse:
    if body.device_id != ctx.device_id:
        raise HTTPException(
            status.HTTP_403_FORBIDDEN, "device_id does not match the authenticated device"
        )
    async with org_session(factory, ctx.organization_id) as session:
        return await ingest(session, ctx, body.events)
```

- [ ] **Step 16: Replace `backend/src/fasol_api/main.py` so it owns the engine and mounts the router**

```python
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

import sentry_sdk
from fastapi import FastAPI
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.settings import Settings, get_settings
from fasol_api.sync.router import router as sync_router


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    if settings.sentry_dsn:
        sentry_sdk.init(dsn=settings.sentry_dsn, environment=settings.env)
    engine = create_async_engine(settings.database_url)

    @asynccontextmanager
    async def lifespan(_: FastAPI) -> AsyncIterator[None]:
        yield
        await engine.dispose()

    app = FastAPI(title="Fasol Doctor API", version="0.1.0", lifespan=lifespan)
    app.state.session_factory = async_sessionmaker(engine, expire_on_commit=False)
    app.include_router(sync_router)

    @app.get("/healthz")
    async def healthz() -> dict[str, str]:
        return {"status": "ok"}

    return app


app = create_app()
```

- [ ] **Step 17: Run the router test**

Run: `uv run pytest tests/sync/test_router.py -v`
Expected: 3 passed

- [ ] **Step 18: Write the failing OpenAPI export test** — `backend/tests/test_openapi_export.py`

```python
import json

from fasol_api.openapi_export import render


def test_exported_openapi_documents_the_sync_push_endpoint():
    doc = json.loads(render())
    assert "post" in doc["paths"]["/v1/sync/push"]
```

- [ ] **Step 19: Run it to make sure it fails**

Run: `uv run pytest tests/test_openapi_export.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_api.openapi_export'`

- [ ] **Step 20: Write `backend/src/fasol_api/openapi_export.py` and register the script**

```python
import json

from fasol_api.main import create_app


def render() -> str:
    return json.dumps(create_app().openapi(), indent=2, sort_keys=True) + "\n"


def main() -> None:
    print(render(), end="")
```

Append this to `backend/pyproject.toml`, then run `uv sync`:

```toml
[project.scripts]
fasol-openapi = "fasol_api.openapi_export:main"
```

- [ ] **Step 21: Generate the committed contract and run everything**

Run:
```bash
uv run fasol-openapi > ../contracts/openapi.json
uv run pytest -v && uv run ruff check . && uv run ruff format --check .
```
Expected: 47 passed in total:
- Tasks 2–3: 9;
- contracts: 18;
- auth: 3;
- schemas: 7;
- service: 6;
- router: 3;
- OpenAPI: 1.

`contracts/openapi.json` contains `"/v1/sync/push"`, and ruff is clean.

- [ ] **Step 22: Commit**

```bash
git add backend/src/fasol_api/ backend/tests/ backend/pyproject.toml backend/uv.lock contracts/openapi.json
git commit -m "feat(backend): idempotent POST /v1/sync/push with local dev auth and OpenAPI export"
```

---

### Task 6: Dart workspace, `fd_domain` event log, ordering rule in both languages

> **Amendment-01 rev 2:** Task 6b retyped this task's Dart interface. Identifiers are extension types (`EventId`, `CaseId`, `ProfileId`, `OrganizationId`, `DeviceId`), `type` is a `CaseEventType`, and `deviceEventTypes` is gone (use `CaseEventType.deviceAuthored`). An unknown type is now a `FormatException`; a server-authored type is still an `ArgumentError`. `backend/src/fasol_api/cases/ordering.py` moved to `cases/domain/ordering.py`. The steps below record the original Task 6 code.

**Files:**
- Create: `mobile/pubspec.yaml`
- Generate: the members `mobile/packages/{fd_domain,fd_inference,fd_data,fd_content}/` (via `dart create`) and `mobile/apps/farmer_app/` (via `flutter create`)
- Create:
  - `mobile/packages/fd_domain/lib/fd_domain.dart`
  - `mobile/packages/fd_domain/lib/src/events/canonical_json.dart`
  - `mobile/packages/fd_domain/lib/src/events/case_event.dart`
  - `mobile/packages/fd_domain/lib/src/events/ordering.dart`
  - `backend/src/fasol_api/cases/__init__.py` (empty)
  - `backend/src/fasol_api/cases/ordering.py`
- Test:
  - `mobile/packages/fd_domain/test/events/canonical_json_test.dart`
  - `mobile/packages/fd_domain/test/events/case_event_test.dart`
  - `mobile/packages/fd_domain/test/events/ordering_test.dart`
  - `backend/tests/cases/test_ordering.py`

**Interfaces:**
- Consumes (Task 4): `contracts/fixtures/v1/{canonical,events,ordering}/…`
- Produces (Dart, `package:fd_domain/fd_domain.dart`):
  - `String canonicalJson(Object? value)`
  - `String canonicalSha256(Map<String, Object?> payload)`
  - `const Set<String> deviceEventTypes`
  - `final class CaseEvent`:
    - fields `eventId, caseId, profileId, organizationId, deviceId` (all `String`), `deviceSeq` (`int`), `type` (`String`), `schemaVersion` (`int`), `deviceTime` (`DateTime`), `contentVersion` (`String`), `modelVersion` (`String?`), `payload` (`Map<String, Object?>`), `payloadSha256` (`String`);
    - constructors `CaseEvent(...)`, `CaseEvent.create(...)` (computes the hash) and `CaseEvent.fromJson(Map)`;
    - method `Map<String, Object?> toEnvelopeJson()`.
  - `final class EventOrderKey({required String eventId, int? serverSeq, int? deviceSeq})`
  - `List<T> orderForProjection<T>(Iterable<T> events, EventOrderKey Function(T) keyOf)`
- Produces (Python):
  - `fasol_api.cases.ordering.OrderKey(event_id: str, server_seq: int | None, device_seq: int | None)`
  - `order_for_projection(keys: list[OrderKey]) -> list[OrderKey]`

- [ ] **Step 1: Write the workspace root** — `mobile/pubspec.yaml`

```yaml
name: fasol_mobile_workspace
publish_to: none

environment:
  sdk: ^3.11.0

workspace:
  - apps/farmer_app
  - packages/fd_domain
  - packages/fd_inference
  - packages/fd_data
  - packages/fd_content
```

- [ ] **Step 2: Generate the members and strip the generated samples**

```bash
cd mobile
mkdir -p packages apps
(cd packages && for p in fd_domain fd_inference fd_data fd_content; do fvm dart create -t package "$p"; done)
(cd apps && fvm flutter create --org dev.fasoldoctor --project-name farmer_app --platforms android farmer_app)
for p in packages/fd_domain packages/fd_inference packages/fd_data packages/fd_content; do
  n=$(basename "$p")
  rm -rf "$p/example" "$p/lib/src/${n}_base.dart" "$p/test/${n}_test.dart"
  printf 'library;\n' > "$p/lib/$n.dart"
done
```

Then edit **all five** member `pubspec.yaml` files (four packages plus `apps/farmer_app`):
- add the top-level key `resolution: workspace`;
- set `environment: sdk: ^3.11.0`.

The package pubspecs should look like this (`fd_domain` shown):

```yaml
name: fd_domain
description: Pure-Dart domain rules for Fasol Doctor (events, decisions, dosing).
version: 0.1.0
publish_to: none
resolution: workspace

environment:
  sdk: ^3.11.0
```

Keep the `dev_dependencies` (`lints`, `test`) that `dart create` generated.

- [ ] **Step 3: Resolve the workspace and add `crypto`**

Run: `fvm flutter pub get && (cd packages/fd_domain && fvm dart pub add crypto) && fvm flutter analyze`
Expected: `Got dependencies!`, then `No issues found!`

- [ ] **Step 4: Write the failing canonical-JSON test** — `mobile/packages/fd_domain/test/events/canonical_json_test.dart`

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  final vectors = (jsonDecode(
    File('../../../contracts/fixtures/v1/canonical/vectors.json').readAsStringSync(),
  ) as Map<String, Object?>)['vectors']! as List<Object?>;

  for (final raw in vectors) {
    final vector = raw! as Map<String, Object?>;
    test('canonical form and hash for ${vector['canonical']}', () {
      final payload = vector['payload']! as Map<String, Object?>;
      expect(canonicalJson(payload), vector['canonical']);
      expect(canonicalSha256(payload), vector['sha256']);
    });
  }

  test('key order does not change the hash, including nested maps and lists', () {
    expect(
      canonicalSha256({'b': 1, 'a': {'y': 2, 'x': [3, {'k': 'v', 'j': 'w'}]}}),
      canonicalSha256({'a': {'x': [3, {'j': 'w', 'k': 'v'}], 'y': 2}, 'b': 1}),
    );
  });
}
```

- [ ] **Step 5: Run it to make sure it fails**

Run: `cd packages/fd_domain && fvm dart test test/events/canonical_json_test.dart`
Expected: compile error `Method not found: 'canonicalJson'`.

- [ ] **Step 6: Write `mobile/packages/fd_domain/lib/src/events/canonical_json.dart` and export it**

```dart
import 'dart:convert';

import 'package:crypto/crypto.dart';

String canonicalJson(Object? value) => jsonEncode(_sorted(value));

String canonicalSha256(Map<String, Object?> payload) =>
    sha256.convert(utf8.encode(canonicalJson(payload))).toString();

Object? _sorted(Object? value) => switch (value) {
      Map() => {
          for (final key in value.keys.cast<String>().toList()..sort())
            key: _sorted(value[key]),
        },
      List() => [for (final item in value) _sorted(item)],
      _ => value,
    };
```

`mobile/packages/fd_domain/lib/fd_domain.dart`:

```dart
library;

export 'src/events/canonical_json.dart';
```

- [ ] **Step 7: Run the canonical-JSON test**

Run: `fvm dart test test/events/canonical_json_test.dart`
Expected: 3 tests passed. This proves Dart and Python produce the same canonical bytes.

- [ ] **Step 8: Write the failing CaseEvent test** — `mobile/packages/fd_domain/test/events/case_event_test.dart`

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

Map<String, Object?> fixture(String name) => jsonDecode(
      File('../../../contracts/fixtures/v1/events/valid/$name').readAsStringSync(),
    ) as Map<String, Object?>;

void main() {
  for (final name in ['case_opened.json', 'evidence_added.json']) {
    test('$name round-trips through CaseEvent unchanged', () {
      final json = fixture(name);
      expect(CaseEvent.fromJson(json).toEnvelopeJson(), equals(json));
    });

    test('$name carries the canonical hash of its payload', () {
      final json = fixture(name);
      expect(canonicalSha256(json['payload']! as Map<String, Object?>), json['payload_sha256']);
    });
  }

  test('create() computes the payload hash and matches the contract fixture', () {
    final json = fixture('case_opened.json');
    final event = CaseEvent.create(
      eventId: json['event_id']! as String,
      caseId: json['case_id']! as String,
      profileId: json['profile_id']! as String,
      organizationId: json['organization_id']! as String,
      deviceId: json['device_id']! as String,
      deviceSeq: 1,
      type: 'case_opened',
      deviceTime: DateTime.utc(2026, 9, 10, 8),
      contentVersion: 'fixture-rice@0.1.0',
      payload: {'union_id': 'fixture-union', 'crop_id': 'rice'},
    );
    expect(event.toEnvelopeJson(), equals(json));
  });

  test('device_time is emitted in UTC with millisecond precision', () {
    final event = CaseEvent.fromJson({
      ...fixture('case_opened.json'),
      'device_time': '2026-09-10T14:00:00.123456+06:00',
    });
    expect(event.toEnvelopeJson()['device_time'], '2026-09-10T08:00:00.123Z');
  });

  test('rejects a type that is not device-authored', () {
    expect(
      () => CaseEvent.fromJson({...fixture('case_opened.json'), 'type': 'case_teleported'}),
      throwsArgumentError,
    );
  });

  test('rejects a device_seq below 1', () {
    expect(
      () => CaseEvent.fromJson({...fixture('case_opened.json'), 'device_seq': 0}),
      throwsArgumentError,
    );
  });
}
```

- [ ] **Step 9: Run it to make sure it fails**

Run: `fvm dart test test/events/case_event_test.dart`
Expected: compile error `Undefined name 'CaseEvent'` (the canonical-hash tests can't run until it compiles).

- [ ] **Step 10: Write `mobile/packages/fd_domain/lib/src/events/case_event.dart` and export it**

```dart
import 'canonical_json.dart';

const deviceEventTypes = <String>{
  'case_opened', 'context_answered', 'evidence_added', 'quality_check_failed',
  'inference_recorded', 'evidence_requested', 'evidence_skipped', 'incidence_recorded',
  'diagnosis_presented', 'treatment_issued', 'action_taken', 'escalation_raised',
  'visit_requested', 'voice_note_attached', 'dispute_raised', 'follow_up_scheduled',
  'outcome_recorded', 'case_shared', 'case_closed', 'consent_granted', 'consent_withdrawn',
};

final class CaseEvent {
  CaseEvent({
    required this.eventId,
    required this.caseId,
    required this.profileId,
    required this.organizationId,
    required this.deviceId,
    required this.deviceSeq,
    required this.type,
    required this.deviceTime,
    required this.contentVersion,
    required this.payload,
    required this.payloadSha256,
    this.modelVersion,
    this.schemaVersion = 1,
  }) {
    if (!deviceEventTypes.contains(type)) {
      throw ArgumentError.value(type, 'type', 'not a device-authored event type');
    }
    if (deviceSeq < 1) {
      throw ArgumentError.value(deviceSeq, 'deviceSeq', 'must be >= 1');
    }
  }

  factory CaseEvent.create({
    required String eventId,
    required String caseId,
    required String profileId,
    required String organizationId,
    required String deviceId,
    required int deviceSeq,
    required String type,
    required DateTime deviceTime,
    required String contentVersion,
    required Map<String, Object?> payload,
    String? modelVersion,
  }) =>
      CaseEvent(
        eventId: eventId,
        caseId: caseId,
        profileId: profileId,
        organizationId: organizationId,
        deviceId: deviceId,
        deviceSeq: deviceSeq,
        type: type,
        deviceTime: deviceTime,
        contentVersion: contentVersion,
        modelVersion: modelVersion,
        payload: payload,
        payloadSha256: canonicalSha256(payload),
      );

  factory CaseEvent.fromJson(Map<String, Object?> json) => CaseEvent(
        eventId: json['event_id']! as String,
        caseId: json['case_id']! as String,
        profileId: json['profile_id']! as String,
        organizationId: json['organization_id']! as String,
        deviceId: json['device_id']! as String,
        deviceSeq: json['device_seq']! as int,
        type: json['type']! as String,
        schemaVersion: json['schema_version']! as int,
        deviceTime: DateTime.parse(json['device_time']! as String),
        contentVersion: json['content_version']! as String,
        modelVersion: json['model_version'] as String?,
        payload: Map<String, Object?>.from(json['payload']! as Map),
        payloadSha256: json['payload_sha256']! as String,
      );

  final String eventId;
  final String caseId;
  final String profileId;
  final String organizationId;
  final String deviceId;
  final int deviceSeq;
  final String type;
  final int schemaVersion;
  final DateTime deviceTime;
  final String contentVersion;
  final String? modelVersion;
  final Map<String, Object?> payload;
  final String payloadSha256;

  Map<String, Object?> toEnvelopeJson() => {
        'event_id': eventId,
        'case_id': caseId,
        'profile_id': profileId,
        'organization_id': organizationId,
        'device_id': deviceId,
        'device_seq': deviceSeq,
        'type': type,
        'schema_version': schemaVersion,
        'device_time': DateTime.fromMillisecondsSinceEpoch(
          deviceTime.millisecondsSinceEpoch,
          isUtc: true,
        ).toIso8601String(),
        'content_version': contentVersion,
        if (modelVersion != null) 'model_version': modelVersion,
        'payload': payload,
        'payload_sha256': payloadSha256,
      };
}
```

Add `export 'src/events/case_event.dart';` to `lib/fd_domain.dart`.

- [ ] **Step 11: Run the CaseEvent test**

Run: `fvm dart test test/events/case_event_test.dart`
Expected: 8 tests passed

- [ ] **Step 12: Write the failing Dart ordering test** — `mobile/packages/fd_domain/test/events/ordering_test.dart`

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  final cases = (jsonDecode(
    File('../../../contracts/fixtures/v1/ordering/merge.json').readAsStringSync(),
  ) as Map<String, Object?>)['cases']! as List<Object?>;

  for (final (index, raw) in cases.indexed) {
    test('contract ordering case $index', () {
      final c = raw! as Map<String, Object?>;
      final keys = [
        for (final e in (c['events']! as List<Object?>).cast<Map<String, Object?>>())
          EventOrderKey(
            eventId: e['event_id']! as String,
            serverSeq: e['server_seq'] as int?,
            deviceSeq: e['device_seq'] as int?,
          ),
      ];
      final ordered = orderForProjection(keys, (k) => k);
      expect([for (final k in ordered) k.eventId], c['expected_order']);
    });
  }

  test('an event with neither sequence number is rejected', () {
    expect(
      () => orderForProjection([const EventOrderKey(eventId: 'x')], (k) => k),
      throwsStateError,
    );
  });
}
```

- [ ] **Step 13: Run it to make sure it fails**

Run: `fvm dart test test/events/ordering_test.dart`
Expected: compile error `Method not found: 'EventOrderKey'`.

- [ ] **Step 14: Write `mobile/packages/fd_domain/lib/src/events/ordering.dart` and export it**

```dart
final class EventOrderKey {
  const EventOrderKey({required this.eventId, this.serverSeq, this.deviceSeq});

  final String eventId;
  final int? serverSeq;
  final int? deviceSeq;
}

List<T> orderForProjection<T>(Iterable<T> events, EventOrderKey Function(T) keyOf) {
  final keyed = [for (final e in events) (e, keyOf(e))];
  for (final (_, k) in keyed) {
    if (k.serverSeq == null && k.deviceSeq == null) {
      throw StateError('event ${k.eventId} has neither server_seq nor device_seq');
    }
  }
  keyed.sort((a, b) {
    final (ka, kb) = (a.$2, b.$2);
    final aSynced = ka.serverSeq != null;
    final bSynced = kb.serverSeq != null;
    if (aSynced != bSynced) return aSynced ? -1 : 1;
    final primary = aSynced
        ? ka.serverSeq!.compareTo(kb.serverSeq!)
        : ka.deviceSeq!.compareTo(kb.deviceSeq!);
    return primary != 0 ? primary : ka.eventId.compareTo(kb.eventId);
  });
  return [for (final (e, _) in keyed) e];
}
```

Add `export 'src/events/ordering.dart';` to `lib/fd_domain.dart`.

- [ ] **Step 15: Run the full `fd_domain` suite**

Run: `fvm dart test && fvm dart analyze`
Expected: 13 tests passed (3 canonical, 8 event, 2 ordering); `No issues found!`

- [ ] **Step 16: Write the failing Python ordering test** — `backend/tests/cases/test_ordering.py`

```python
import json
from pathlib import Path

import pytest

from fasol_api.cases.ordering import OrderKey, order_for_projection

MERGE = json.loads(
    (Path(__file__).resolve().parents[3] / "contracts/fixtures/v1/ordering/merge.json").read_text()
)


@pytest.mark.parametrize("case", MERGE["cases"], ids=lambda c: f"{len(c['events'])}-events")
def test_contract_ordering_case(case):
    keys = [OrderKey(e["event_id"], e["server_seq"], e["device_seq"]) for e in case["events"]]
    assert [k.event_id for k in order_for_projection(keys)] == case["expected_order"]


def test_event_without_any_sequence_is_rejected():
    with pytest.raises(ValueError, match="neither"):
        order_for_projection([OrderKey("x", None, None)])
```

- [ ] **Step 17: Run it to make sure it fails**

Run: `cd ../../../backend && uv run pytest tests/cases/test_ordering.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_api.cases'`

- [ ] **Step 18: Create `backend/src/fasol_api/cases/__init__.py` (empty) and write `backend/src/fasol_api/cases/ordering.py`**

```python
from dataclasses import dataclass


@dataclass(frozen=True)
class OrderKey:
    event_id: str
    server_seq: int | None
    device_seq: int | None


def order_for_projection(keys: list[OrderKey]) -> list[OrderKey]:
    for key in keys:
        if key.server_seq is None and key.device_seq is None:
            raise ValueError(f"event {key.event_id} has neither server_seq nor device_seq")

    def sort_key(key: OrderKey) -> tuple[int, int, str]:
        if key.server_seq is not None:
            return (0, key.server_seq, key.event_id)
        return (1, key.device_seq or 0, key.event_id)

    return sorted(keys, key=sort_key)
```

- [ ] **Step 19: Run the Python ordering test and the backend suite**

Run: `uv run pytest -v && uv run ruff check . && uv run ruff format --check .`
Expected: 49 passed (47 + 2); ruff clean.

- [ ] **Step 20: Commit**

```bash
git add mobile/ backend/src/fasol_api/cases/ backend/tests/cases/
git commit -m "feat(domain): Dart workspace, CaseEvent envelope, canonical hashing and shared ordering rule"
```

---

### Task 6b: Clean Architecture layers (amendment-01 rev 2)

Added on 2026-09-10, when the owner approved amendment-01 rev 2. It puts the layers in place before Tasks 5, 7, 8 and 10 build on them. **Status: done and verified; committed on branch `feat/t6b-clean-architecture`.**

**Files:**
- Create in `mobile/packages/fd_domain/lib/src/`:
  - `ids.dart`
  - `events/case_event_type.dart`, `events/case_payload.dart`, `events/event_codec.dart`
  - `cases/case_rules.dart`, `cases/case_decider.dart`
- Modify: `mobile/packages/fd_domain/lib/src/events/case_event.dart` (typed identifiers and `CaseEventType`; `deviceEventTypes` removed), `mobile/packages/fd_domain/lib/fd_domain.dart` (exports)
- Create the package `mobile/packages/fd_application/`:
  - `lib/fd_application.dart`
  - `lib/src/shared/device_context.dart`, `lib/src/shared/ports/{clock,id_generator}.dart`
  - `lib/src/cases/ports/case_event_store.dart`, `lib/src/cases/use_cases/handle_case_command.dart`
  - `lib/src/content/ports/agronomy_rules.dart`
- Create the packages `mobile/packages/fd_ui_kit/` and `mobile/packages/fd_farmer_ui/` (empty libraries; Flutter only; no adapter dependency)
- Create: `mobile/tool/check_layers.dart`, `mobile/analysis_options.yaml`
- Modify: `mobile/pubspec.yaml` (workspace members; root dev dependencies `lints`, `test`, `yaml`), `mobile/apps/farmer_app/pubspec.yaml` (depends on `fd_farmer_ui`)
- Move, with no behaviour change:
  - `backend/src/fasol_api/settings.py` and `db.py` → `backend/src/fasol_api/shared/infrastructure/`
  - `backend/src/fasol_api/cases/ordering.py` → `backend/src/fasol_api/cases/domain/ordering.py`
  - their tests → `backend/tests/shared/infrastructure/` and `backend/tests/cases/domain/`
- Modify: `backend/src/fasol_api/main.py`, `backend/alembic/env.py`, `backend/tests/conftest.py` (imports); `backend/pyproject.toml` (`import-linter` dev dependency and three contracts)
- Test:
  - `mobile/packages/fd_domain/test/events/{case_event_type,case_payload,event_codec}_test.dart`; `test/events/case_event_test.dart` (retyped); `test/cases/{case_rules,case_decider}_test.dart`
  - `mobile/packages/fd_application/test/cases/handle_case_command_test.dart`, with fakes in `test/support/fakes.dart`
  - `mobile/test/check_layers_test.dart`

**Interfaces:**
- Produces (Dart, `package:fd_domain/fd_domain.dart`):
  - extension types `EventId`, `CaseId`, `ProfileId`, `OrganizationId`, `DeviceId` over `String`;
  - `enum CaseEventType` with `String wire`, `bool deviceAuthored` and `static CaseEventType fromWire(String)` (an unknown name is a `FormatException`);
  - `CaseEvent` fields retyped to those identifiers and to `CaseEventType`. The envelope JSON is unchanged;
  - `sealed class CasePayload` (`CaseEventType get type`, `Map<String, Object?> toJson()`): `CaseOpened`, `EvidenceAdded`, the provisional `EvidenceRequested` and `CaseClosed`, and `UntypedPayload` for types whose payload schema is not frozen yet;
  - `EventCodec({int currentSchemaVersion = 1, Map<(CaseEventType, int), Upcaster> upcasters = const {}})`, with `CasePayload decode(CaseEvent event)`;
  - `CaseRules({int maxExtraAsks = 3})`: a pack may lower the cap, never raise it;
  - `CaseStatus`, `CaseState`, `sealed CaseCommand` (`OpenCase`, `AddEvidence`, `RequestEvidence`, `CloseCase`), `sealed CaseDecision` (`CaseAccepted(events)`, `CaseRejected(reason)`), `enum CaseRejection`, and `CaseDecider.evolve`, `CaseDecider.replay`, `CaseDecider.decide`.
- Produces (Dart, `package:fd_application/fd_application.dart`):
  - the ports `CaseEventStore` (`eventsFor`, `append(List<EventDraft>)`), `AgronomyRules` (`activeVersion`, `forVersion`), `Clock` and `IdGenerator`, plus `EventDraft.toEvent(deviceSeq:)` and `DeviceContext`;
  - `HandleCaseCommand`, returning `sealed CaseOutcome`: `CaseUpdated`, `CaseCommandRejected` or `ContentPackMissing`.
- Produces (Python): `fasol_api.shared.infrastructure.settings`, `fasol_api.shared.infrastructure.db` and `fasol_api.cases.domain.ordering`, with the same contents as before. Later tasks import from these paths.
- Produces (tooling), for Task 11's `architecture` job:
  - `cd backend && uv run lint-imports`, which checks three contracts;
  - `cd mobile && fvm dart run tool/check_layers.dart`.

- [x] **Step 1: Typed identifiers, `CaseEventType`, typed payloads and `EventCodec`.** Tests first, including "device-authored types are exactly the envelope contract enum" and "upcasting never changes the stored envelope payload".
- [x] **Step 2: The case decider and `CaseRules`.** Tests first, as given/when/then. `fd_domain`: 48 tests pass (13 before this task); `dart analyze` is clean.
- [x] **Step 3: `fd_application` with `HandleCaseCommand`.** Tests first, against in-memory fakes, including "the pinned pack decides, not the active one". 5 tests pass.
- [x] **Step 4: Move the three backend files and their tests.** Backend suite: 29 passed, the same as before; `ruff` is clean.
- [x] **Step 5: import-linter contracts.** `uv run lint-imports`: 3 kept, 0 broken. A throwaway file in `cases/domain` that imported `fastapi` broke the framework-free contract as expected, and was removed.
- [x] **Step 6: `fd_ui_kit` and `fd_farmer_ui`**, created empty; `farmer_app` depends on `fd_farmer_ui`. `flutter analyze` on all eight workspace members finds no issues, and the `farmer_app` widget test still passes.
- [x] **Step 7: `tool/check_layers.dart`.** Tests first: 11 pass, including "the real workspace passes"; the command prints `check_layers: OK`.
- [x] **Step 8: Commit.** Five commits on `feat/t6b-clean-architecture`, made by Claude at the owner's explicit request on 2026-09-10. Not pushed.

### Task 7: `DecisionPolicy` — the one place that decides abstain, out-of-scope and band

> **Amendment-01 rev 2:** unchanged; it is domain code. One follow-up from Task 6b: retype `EvidenceAdded.evidenceType` and `EvidenceRequested.evidenceType` in `fd_domain/lib/src/events/case_payload.dart` from `String` to `EvidenceType`, keeping the same wire names.
>
> **Status (2026-09-10): Steps 1–10 done and verified on branch `feat/t7-decision-policy`; not committed (Step 11 waits for the owner).** Differences from the steps below:
> - Step 10 now expects **66** tests rather than 30. The count is 48 after Task 6b, plus 3 evidence, 3 calibration, 11 policy and 1 new payload test ("an unknown evidence type in a payload is a format error").
> - The follow-up above also retypes the `AddEvidence` and `RequestEvidence` commands in `cases/case_decider.dart`, so a command can't carry a string that no payload accepts.
> - `fd_application` stays green (5 tests), `tool/check_layers.dart` reports OK, and `flutter analyze` is clean.

In code, "rules decide, AI explains" means one thing: the model only ever produces `ModelScores`, and only this policy turns them into the PRD's `InferenceResult`. Calibration (temperature, per-class floors, band cutoffs) ships inside the **model pack** (plan §4.4) and is passed in here.

**Files:**
- Create in `mobile/packages/fd_domain/lib/src/`:
  - `evidence/evidence.dart`
  - `decision/calibration.dart`
  - `decision/inference_result.dart`
  - `decision/decision_policy.dart`
- Modify: `mobile/packages/fd_domain/lib/fd_domain.dart` (exports)
- Test in `mobile/packages/fd_domain/test/`:
  - `evidence/evidence_test.dart`
  - `decision/calibration_test.dart`
  - `decision/decision_policy_test.dart`

**Interfaces:**
- Consumes: `contracts/fixtures/v1/inference/valid/confident.json` (Task 4).
- Produces (all exported from `package:fd_domain/fd_domain.dart`):
  - `enum EvidenceType { leafCloseup, lesionMargin, wholePlant, leafUnderside, stemBase, fieldWide, incidencePlant }`, with `String wire` and `static EvidenceType fromWire(String)`.
  - `final class ModelScores({required String modelVersion, required Map<String, double> scores, List<String> observedSigns = const [], int latencyMs = 0})`, plus `factory ModelScores.fromJson(Map<String, Object?> json, {required String modelVersion})`.
  - `final class ScoredEvidence({required EvidenceType evidenceType, required ModelScores scores, double qualityWeight = 1.0})`.
  - `final class Calibration({required double temperature, required double defaultFloor, required double verySureAt, required double fairlySureAt, Map<String, double> classFloors = const {}, String outOfScopeId = 'not_rice_leaf'})`, plus `Calibration.fromJson(Map)` and `double floorFor(String problemId)`.
  - `enum ConfidenceBand { verySure, fairlySure, unsure, dontKnow }` and `enum AbstainReason { belowClassFloor, outOfScope }`, each with `String wire`.
  - `final class Candidate(String problemId, double score)`.
  - `final class InferenceResult`:
    - fields `modelVersion`, `contentVersion`, `candidates`, `band`, `abstainReason`, `observedSigns`, `evidenceCount`;
    - getters `bool abstain`, `Candidate top`;
    - `Map<String, Object?> toJson()` in the contract shape;
    - `static const contractVersion = '1.0.0'`.
  - `final class DecisionPolicy({required Calibration calibration, required Set<EvidenceType> modelEligible, required String contentVersion})`, plus `InferenceResult decide(List<ScoredEvidence> evidence)`.

**Decision rules (implemented and tested below):**
1. Only evidence types in `modelEligible` count. If none are left, that is an `ArgumentError`.
2. All counted evidence must come from **one** model version; otherwise throw `StateError`.
3. Combine the evidence by taking the quality-weighted mean of the log-probabilities, then apply a softmax at the calibration temperature.
4. Rank candidates by score, highest first; ties break on `problemId`.
5. If the top candidate is `outOfScopeId`, abstain with reason `outOfScope`. If its score is below `floorFor(top)`, abstain with reason `belowClassFloor`. Either way the band is `dontKnow`.
6. Otherwise the band is `verySure` if the score is ≥ `verySureAt`, `fairlySure` if ≥ `fairlySureAt`, and `unsure` below that.

- [ ] **Step 1: Write the failing evidence and calibration tests**

`mobile/packages/fd_domain/test/evidence/evidence_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('evidence types round-trip through their wire names', () {
    for (final type in EvidenceType.values) {
      expect(EvidenceType.fromWire(type.wire), type);
    }
  });

  test('an unknown evidence type is a format error', () {
    expect(() => EvidenceType.fromWire('selfie'), throwsFormatException);
  });

  test('ModelScores.fromJson accepts integer scores', () {
    final scores = ModelScores.fromJson(
      {'scores': {'healthy': 1, 'not_rice_leaf': 0}, 'observed_signs': ['yellowing']},
      modelVersion: 'placeholder-0.1.0',
    );
    expect(scores.scores, {'healthy': 1.0, 'not_rice_leaf': 0.0});
    expect(scores.observedSigns, ['yellowing']);
    expect(scores.modelVersion, 'placeholder-0.1.0');
  });
}
```

`mobile/packages/fd_domain/test/decision/calibration_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

Map<String, Object?> calibrationJson({num temperature = 1.5, num verySure = 0.85, num fairlySure = 0.65}) => {
      'temperature': temperature,
      'default_floor': 0.5,
      'class_floors': {'tungro': 0.7},
      'bands': {'very_sure': verySure, 'fairly_sure': fairlySure},
    };

void main() {
  test('reads the model-pack calibration shape', () {
    final calibration = Calibration.fromJson(calibrationJson());
    expect(calibration.temperature, 1.5);
    expect(calibration.floorFor('tungro'), 0.7);
    expect(calibration.floorFor('brown_spot'), 0.5);
    expect(calibration.outOfScopeId, 'not_rice_leaf');
  });

  test('rejects a non-positive temperature', () {
    expect(() => Calibration.fromJson(calibrationJson(temperature: 0)), throwsArgumentError);
  });

  test('rejects bands where fairly_sure exceeds very_sure', () {
    expect(
      () => Calibration.fromJson(calibrationJson(verySure: 0.6, fairlySure: 0.7)),
      throwsArgumentError,
    );
  });
}
```

- [ ] **Step 2: Run them to make sure they fail**

Run: `cd mobile/packages/fd_domain && fvm dart test test/evidence test/decision`
Expected: compile errors `Undefined name 'EvidenceType'` and `Undefined name 'Calibration'`.

- [ ] **Step 3: Write `lib/src/evidence/evidence.dart`**

```dart
enum EvidenceType {
  leafCloseup('leaf_closeup'),
  lesionMargin('lesion_margin'),
  wholePlant('whole_plant'),
  leafUnderside('leaf_underside'),
  stemBase('stem_base'),
  fieldWide('field_wide'),
  incidencePlant('incidence_plant');

  const EvidenceType(this.wire);

  final String wire;

  static EvidenceType fromWire(String wire) => values.firstWhere(
        (type) => type.wire == wire,
        orElse: () => throw FormatException('unknown evidence type: $wire'),
      );
}

final class ModelScores {
  const ModelScores({
    required this.modelVersion,
    required this.scores,
    this.observedSigns = const [],
    this.latencyMs = 0,
  });

  factory ModelScores.fromJson(Map<String, Object?> json, {required String modelVersion}) =>
      ModelScores(
        modelVersion: modelVersion,
        scores: {
          for (final entry in (json['scores']! as Map).entries)
            entry.key as String: (entry.value as num).toDouble(),
        },
        observedSigns: [
          for (final sign in (json['observed_signs'] as List?) ?? const []) sign as String,
        ],
      );

  final String modelVersion;
  final Map<String, double> scores;
  final List<String> observedSigns;
  final int latencyMs;
}

final class ScoredEvidence {
  const ScoredEvidence({
    required this.evidenceType,
    required this.scores,
    this.qualityWeight = 1.0,
  });

  final EvidenceType evidenceType;
  final ModelScores scores;
  final double qualityWeight;
}
```

- [ ] **Step 4: Write `lib/src/decision/calibration.dart`**

```dart
final class Calibration {
  const Calibration({
    required this.temperature,
    required this.defaultFloor,
    required this.verySureAt,
    required this.fairlySureAt,
    this.classFloors = const {},
    this.outOfScopeId = 'not_rice_leaf',
  });

  factory Calibration.fromJson(Map<String, Object?> json) {
    final bands = json['bands']! as Map<String, Object?>;
    final temperature = (json['temperature']! as num).toDouble();
    final verySure = (bands['very_sure']! as num).toDouble();
    final fairlySure = (bands['fairly_sure']! as num).toDouble();
    if (temperature <= 0) {
      throw ArgumentError.value(temperature, 'temperature', 'must be > 0');
    }
    if (fairlySure > verySure) {
      throw ArgumentError('fairly_sure ($fairlySure) exceeds very_sure ($verySure)');
    }
    return Calibration(
      temperature: temperature,
      defaultFloor: (json['default_floor']! as num).toDouble(),
      verySureAt: verySure,
      fairlySureAt: fairlySure,
      classFloors: {
        for (final entry in ((json['class_floors'] as Map?) ?? const {}).entries)
          entry.key as String: (entry.value as num).toDouble(),
      },
      outOfScopeId: (json['out_of_scope_id'] as String?) ?? 'not_rice_leaf',
    );
  }

  final double temperature;
  final double defaultFloor;
  final double verySureAt;
  final double fairlySureAt;
  final Map<String, double> classFloors;
  final String outOfScopeId;

  double floorFor(String problemId) => classFloors[problemId] ?? defaultFloor;
}
```

Add `export 'src/evidence/evidence.dart';` and `export 'src/decision/calibration.dart';` to `lib/fd_domain.dart`.

- [ ] **Step 5: Run the evidence and calibration tests**

Run: `fvm dart test test/evidence test/decision/calibration_test.dart`
Expected: 6 tests passed

- [ ] **Step 6: Write the failing policy test** — `mobile/packages/fd_domain/test/decision/decision_policy_test.dart`

The expected numbers are hand-computed from the rules above. For example, the "decisive follow-up" case combines `(ln 0.6 + ln 0.95) / 2` for blight and normalises, giving about 0.852.

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const _calibration = Calibration(
  temperature: 1,
  defaultFloor: 0.5,
  verySureAt: 0.85,
  fairlySureAt: 0.65,
);

const confident = {
  'bacterial_leaf_blight': 0.9, 'brown_spot': 0.05, 'tungro': 0.03, 'healthy': 0.01, 'not_rice_leaf': 0.01,
};
const lookalike = {
  'bacterial_leaf_blight': 0.4, 'brown_spot': 0.35, 'tungro': 0.15, 'healthy': 0.05, 'not_rice_leaf': 0.05,
};
const notRice = {
  'not_rice_leaf': 0.7, 'bacterial_leaf_blight': 0.1, 'brown_spot': 0.1, 'tungro': 0.05, 'healthy': 0.05,
};
const firstLook = {
  'bacterial_leaf_blight': 0.6, 'brown_spot': 0.3, 'tungro': 0.05, 'healthy': 0.03, 'not_rice_leaf': 0.02,
};
const sharpMargin = {
  'bacterial_leaf_blight': 0.95, 'brown_spot': 0.02, 'tungro': 0.01, 'healthy': 0.01, 'not_rice_leaf': 0.01,
};
const disagrees = {
  'brown_spot': 0.9, 'bacterial_leaf_blight': 0.05, 'tungro': 0.02, 'healthy': 0.02, 'not_rice_leaf': 0.01,
};

ScoredEvidence shot(
  Map<String, double> scores, {
  EvidenceType type = EvidenceType.leafCloseup,
  String version = 'placeholder-0.1.0',
  double weight = 1,
}) =>
    ScoredEvidence(
      evidenceType: type,
      scores: ModelScores(modelVersion: version, scores: scores),
      qualityWeight: weight,
    );

DecisionPolicy policy([Calibration calibration = _calibration]) => DecisionPolicy(
      calibration: calibration,
      modelEligible: const {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
      contentVersion: 'fixture-rice@0.1.0',
    );

void main() {
  test('a confident single leaf is very sure and matches the contract fixture', () {
    final result = policy().decide([shot(confident)]);
    final fixture = jsonDecode(
      File('../../../contracts/fixtures/v1/inference/valid/confident.json').readAsStringSync(),
    ) as Map<String, Object?>;

    expect(result.band, ConfidenceBand.verySure);
    expect(result.abstain, isFalse);
    expect(result.top.problemId, 'bacterial_leaf_blight');
    expect(result.top.score, closeTo(0.9, 1e-9));

    final json = result.toJson();
    expect(json.keys.toSet(), fixture.keys.toSet());
    expect(json['band'], fixture['band']);
    expect(json['abstain_reason'], fixture['abstain_reason']);
    expect(
      [for (final c in json['candidates']! as List) (c as Map)['problem_id']],
      [for (final c in fixture['candidates']! as List) (c as Map)['problem_id']],
    );
  });

  test('a top candidate below its class floor abstains', () {
    final result = policy().decide([shot(lookalike)]);
    expect(result.abstainReason, AbstainReason.belowClassFloor);
    expect(result.band, ConfidenceBand.dontKnow);
  });

  test('a per-class floor overrides the default floor', () {
    const lenient = Calibration(
      temperature: 1,
      defaultFloor: 0.5,
      verySureAt: 0.85,
      fairlySureAt: 0.65,
      classFloors: {'bacterial_leaf_blight': 0.3},
    );
    final result = policy(lenient).decide([shot(lookalike)]);
    expect(result.abstain, isFalse);
    expect(result.band, ConfidenceBand.unsure);
  });

  test('"not a rice leaf" on top is out of scope, never a diagnosis', () {
    final result = policy().decide([shot(notRice)]);
    expect(result.abstainReason, AbstainReason.outOfScope);
    expect(result.band, ConfidenceBand.dontKnow);
  });

  test('evidence types the pack marks ineligible are ignored', () {
    final result = policy().decide([shot(confident), shot(disagrees, type: EvidenceType.fieldWide)]);
    expect(result.evidenceCount, 1);
    expect(result.top.score, closeTo(0.9, 1e-9));
  });

  test('scores from two model versions are never combined', () {
    expect(
      () => policy().decide([shot(confident), shot(confident, version: 'rice-v1.0.0')]),
      throwsStateError,
    );
  });

  test('a decisive follow-up shot raises certainty', () {
    final one = policy().decide([shot(firstLook)]);
    final two = policy().decide([shot(firstLook), shot(sharpMargin, type: EvidenceType.lesionMargin)]);
    expect(one.top.score, closeTo(0.6, 1e-9));
    expect(two.top.problemId, 'bacterial_leaf_blight');
    expect(two.top.score, greaterThan(0.8));
  });

  test('contradicting evidence lowers the original leader', () {
    final two = policy().decide([shot(firstLook), shot(disagrees)]);
    final blight = two.candidates.firstWhere((c) => c.problemId == 'bacterial_leaf_blight');
    expect(blight.score, lessThan(0.6));
  });

  test('a low-quality image carries less weight', () {
    final result = policy().decide([shot(confident), shot(disagrees, weight: 0.1)]);
    expect(result.top.problemId, 'bacterial_leaf_blight');
  });

  test('a temperature above 1 flattens confidence', () {
    const flat = Calibration(temperature: 2, defaultFloor: 0.5, verySureAt: 0.85, fairlySureAt: 0.65);
    expect(policy(flat).decide([shot(confident)]).top.score, lessThan(0.9));
  });

  test('deciding with no eligible evidence is an error', () {
    expect(
      () => policy().decide([shot(confident, type: EvidenceType.fieldWide)]),
      throwsArgumentError,
    );
  });
}
```

- [ ] **Step 7: Run it to make sure it fails**

Run: `fvm dart test test/decision/decision_policy_test.dart`
Expected: compile error `Method not found: 'DecisionPolicy'`.

- [ ] **Step 8: Write `lib/src/decision/inference_result.dart`**

```dart
enum ConfidenceBand {
  verySure('very_sure'),
  fairlySure('fairly_sure'),
  unsure('unsure'),
  dontKnow('dont_know');

  const ConfidenceBand(this.wire);

  final String wire;
}

enum AbstainReason {
  belowClassFloor('below_class_floor'),
  outOfScope('out_of_scope');

  const AbstainReason(this.wire);

  final String wire;
}

final class Candidate {
  const Candidate(this.problemId, this.score);

  final String problemId;
  final double score;
}

final class InferenceResult {
  const InferenceResult({
    required this.modelVersion,
    required this.contentVersion,
    required this.candidates,
    required this.band,
    required this.abstainReason,
    required this.observedSigns,
    required this.evidenceCount,
  });

  static const contractVersion = '1.0.0';

  final String modelVersion;
  final String contentVersion;
  final List<Candidate> candidates;
  final ConfidenceBand band;
  final AbstainReason? abstainReason;
  final List<String> observedSigns;
  final int evidenceCount;

  bool get abstain => abstainReason != null;

  Candidate get top => candidates.first;

  Map<String, Object?> toJson() => {
        'contract_version': contractVersion,
        'model_version': modelVersion,
        'content_version': contentVersion,
        'candidates': [
          for (final c in candidates) {'problem_id': c.problemId, 'score': c.score},
        ],
        'band': band.wire,
        'abstain': abstain,
        'abstain_reason': abstainReason?.wire,
        'observed_signs': observedSigns,
        'evidence_count': evidenceCount,
      };
}
```

- [ ] **Step 9: Write `lib/src/decision/decision_policy.dart` and export both new files**

```dart
import 'dart:math' as math;

import '../evidence/evidence.dart';
import 'calibration.dart';
import 'inference_result.dart';

final class DecisionPolicy {
  const DecisionPolicy({
    required this.calibration,
    required this.modelEligible,
    required this.contentVersion,
  });

  static const _epsilon = 1e-6;

  final Calibration calibration;
  final Set<EvidenceType> modelEligible;
  final String contentVersion;

  InferenceResult decide(List<ScoredEvidence> evidence) {
    final eligible = [for (final e in evidence) if (modelEligible.contains(e.evidenceType)) e];
    if (eligible.isEmpty) {
      throw ArgumentError('no model-eligible evidence to decide on');
    }
    final versions = {for (final e in eligible) e.scores.modelVersion};
    if (versions.length > 1) {
      throw StateError('cannot combine scores from model versions $versions');
    }

    final totalWeight = eligible.fold<double>(0, (sum, e) => sum + e.qualityWeight);
    final classes = eligible.first.scores.scores.keys;
    final meanLogProb = {
      for (final c in classes)
        c: eligible.fold<double>(
              0,
              (sum, e) => sum + e.qualityWeight * math.log(math.max(e.scores.scores[c] ?? 0, _epsilon)),
            ) /
            totalWeight,
    };
    final calibrated = _softmax(meanLogProb, calibration.temperature);
    final candidates = [for (final entry in calibrated.entries) Candidate(entry.key, entry.value)]
      ..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return byScore != 0 ? byScore : a.problemId.compareTo(b.problemId);
      });

    final top = candidates.first;
    final AbstainReason? reason;
    if (top.problemId == calibration.outOfScopeId) {
      reason = AbstainReason.outOfScope;
    } else if (top.score < calibration.floorFor(top.problemId)) {
      reason = AbstainReason.belowClassFloor;
    } else {
      reason = null;
    }

    return InferenceResult(
      modelVersion: versions.single,
      contentVersion: contentVersion,
      candidates: candidates,
      band: reason != null ? ConfidenceBand.dontKnow : _band(top.score),
      abstainReason: reason,
      observedSigns: {for (final e in eligible) ...e.scores.observedSigns}.toList(),
      evidenceCount: eligible.length,
    );
  }

  ConfidenceBand _band(double score) {
    if (score >= calibration.verySureAt) return ConfidenceBand.verySure;
    if (score >= calibration.fairlySureAt) return ConfidenceBand.fairlySure;
    return ConfidenceBand.unsure;
  }

  static Map<String, double> _softmax(Map<String, double> logits, double temperature) {
    final maxLogit = logits.values.reduce((a, b) => math.max(a, b));
    final exps = {
      for (final e in logits.entries) e.key: math.exp((e.value - maxLogit) / temperature),
    };
    final sum = exps.values.fold<double>(0, (s, v) => s + v);
    return {for (final e in exps.entries) e.key: e.value / sum};
  }
}
```

Add `export 'src/decision/inference_result.dart';` and `export 'src/decision/decision_policy.dart';` to `lib/fd_domain.dart`.

- [ ] **Step 10: Run the full `fd_domain` suite**

Run: `fvm dart test && fvm dart analyze`
Expected: 30 tests passed (13 from Task 6 + 3 evidence + 3 calibration + 11 policy); `No issues found!`

- [ ] **Step 11: Commit**

```bash
git add mobile/packages/fd_domain/
git commit -m "feat(domain): DecisionPolicy owns abstain, out-of-scope and confidence band"
```

---

### Task 8: `fd_inference` — model interface, scripted placeholder, frame-quality math

> **Amendment-01 rev 2:** declare `DiagnosisModel`, `ModelInput` and a `ModelRegistry` port in `fd_application` (`lib/src/diagnosis/ports/`) — **but see the status note below: `ModelRegistry` itself was deferred to Task 10, not declared here.** `ModelRegistry.forVersion(modelVersion)` returns the model together with the `Calibration` from the same model pack. `fd_inference` depends on `fd_application`, and `PlaceholderModel` implements `DiagnosisModel`. The placeholder fixtures and the frame-quality math are unchanged. Run `fvm dart run tool/check_layers.dart` from `mobile/` before committing.
>
> **Status (2026-09-10): Steps 1–10 done and verified on branch `feat/t8-inference`; not committed (Step 11 waits for the owner).** Differences from the steps below:
> - **Where the interface lives.** `ModelInput` and `DiagnosisModel` are in `fd_application/lib/src/diagnosis/ports/diagnosis_model.dart`, not in `fd_inference/lib/src/diagnosis_model.dart`. `fd_inference` does not re-export them, so `placeholder_model_test.dart` also imports `package:fd_application/fd_application.dart`.
> - **Dependencies.** Step 2 adds both `fd_domain` and `fd_application` as path dependencies.
> - **`ModelRegistry` moves to Task 10.** Nothing calls it before `DiagnoseEvidence`, and amendment §7 rules out a port without a consumer.
> - **A lint-friendly wildcard.** The frame-quality test uses `(_, _)` instead of `(_, __)`.
> - **Results.** `fd_inference`: 10 tests pass. `fd_application` (5), `fd_domain` (66) and `check_layers` (11) stay green, `tool/check_layers.dart` reports OK, and `flutter analyze` finds no issues.

`fd_inference` stays pure Dart. The LiteRT-backed model goes in a separate plugin package, `fd_inference_litert`, created in Phase 1 once spike S2 has picked the runtime (plan §3.1, §11). The frame-quality math built here is production code. Spike S1 measures its speed on real phones.

**Files:**
- Create in `mobile/packages/fd_inference/lib/`:
  - `fd_inference.dart`
  - `src/diagnosis_model.dart` — **as built:** `fd_application/lib/src/diagnosis/ports/diagnosis_model.dart` instead; see the status note above.
  - `src/placeholder_model.dart`
  - `src/quality/frame_quality.dart`
- Create in `contracts/fixtures/v1/placeholder/`:
  - `confident_blb.json`
  - `lookalike_then_margin.json`
  - `out_of_scope.json`
- Test in `mobile/packages/fd_inference/test/`:
  - `placeholder_model_test.dart`
  - `quality/frame_quality_test.dart`

**Interfaces:**
- Consumes (Task 7): `EvidenceType`, `ModelScores`, `ScoredEvidence`, `Calibration`, `DecisionPolicy`, `ConfidenceBand`, `AbstainReason`, `InferenceResult`.
- Produces (exported from `package:fd_inference/fd_inference.dart`):
  - `ModelInput` and `DiagnosisModel` — **as built:** exported from `package:fd_application/fd_application.dart` instead (`fd_application/lib/src/diagnosis/ports/diagnosis_model.dart`); `fd_inference` does not re-export them. See the status note above.
    - `ModelInput` constructor: `const ModelInput({required String imagePath, required String cropId, required EvidenceType evidenceType, String? growthStageId})`.
    - `DiagnosisModel`, an `abstract interface class`:
      - `String get modelVersion`
      - `Future<ModelScores> score(ModelInput input)`
  - `PlaceholderModel`, a `final class` that implements `DiagnosisModel`:
    - constructor `PlaceholderModel({required String modelVersion, required List<ModelScores> script})`;
    - factory `PlaceholderModel.fromJson(Map<String, Object?>)`.
    - It replays its script in order and wraps around. An empty script throws `ArgumentError`.
  - `LumaPlane`:
    - constructor `LumaPlane({required Uint8List bytes, required int width, required int height, required int rowStride})`;
    - method `int at(int x, int y)`.
  - `FrameQuality`:
    - fields `double sharpness`, `double meanLuma`, `double glareFraction`;
    - `static FrameQuality measure(LumaPlane plane, {int step = 2})`.

- [ ] **Step 1: Write the placeholder script fixtures**

`contracts/fixtures/v1/placeholder/confident_blb.json`:

```json
{
  "model_version": "placeholder-0.1.0",
  "script": [
    {
      "scores": { "bacterial_leaf_blight": 0.9, "brown_spot": 0.05, "tungro": 0.03, "healthy": 0.01, "not_rice_leaf": 0.01 },
      "observed_signs": []
    }
  ]
}
```

`contracts/fixtures/v1/placeholder/lookalike_then_margin.json`:

```json
{
  "model_version": "placeholder-0.1.0",
  "script": [
    {
      "scores": { "bacterial_leaf_blight": 0.6, "brown_spot": 0.3, "tungro": 0.05, "healthy": 0.03, "not_rice_leaf": 0.02 },
      "observed_signs": []
    },
    {
      "scores": { "bacterial_leaf_blight": 0.95, "brown_spot": 0.02, "tungro": 0.01, "healthy": 0.01, "not_rice_leaf": 0.01 },
      "observed_signs": []
    }
  ]
}
```

`contracts/fixtures/v1/placeholder/out_of_scope.json`:

```json
{
  "model_version": "placeholder-0.1.0",
  "script": [
    {
      "scores": { "not_rice_leaf": 0.7, "bacterial_leaf_blight": 0.1, "brown_spot": 0.1, "tungro": 0.05, "healthy": 0.05 },
      "observed_signs": []
    }
  ]
}
```

- [ ] **Step 2: Depend on `fd_domain`**

Run: `cd mobile/packages/fd_inference && fvm dart pub add 'fd_domain:{"path":"../fd_domain"}'`
Expected: `fd_domain` appears under `dependencies` in `pubspec.yaml`.

- [ ] **Step 3: Write the failing placeholder test** — `mobile/packages/fd_inference/test/placeholder_model_test.dart`

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

PlaceholderModel load(String name) => PlaceholderModel.fromJson(
      jsonDecode(File('../../../contracts/fixtures/v1/placeholder/$name').readAsStringSync())
          as Map<String, Object?>,
    );

const input = ModelInput(
  imagePath: 'unused.jpg',
  cropId: 'rice',
  evidenceType: EvidenceType.leafCloseup,
);

const policy = DecisionPolicy(
  calibration: Calibration(temperature: 1, defaultFloor: 0.5, verySureAt: 0.85, fairlySureAt: 0.65),
  modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
  contentVersion: 'fixture-rice@0.1.0',
);

void main() {
  test('replays its script in order and stamps its model version', () async {
    final model = load('lookalike_then_margin.json');
    final first = await model.score(input);
    final second = await model.score(input);
    expect(first.modelVersion, 'placeholder-0.1.0');
    expect(first.scores['bacterial_leaf_blight'], 0.6);
    expect(second.scores['bacterial_leaf_blight'], 0.95);
  });

  test('wraps around when the script runs out', () async {
    final model = load('confident_blb.json');
    await model.score(input);
    expect((await model.score(input)).scores['bacterial_leaf_blight'], 0.9);
  });

  test('an empty script is rejected at construction', () {
    expect(
      () => PlaceholderModel(modelVersion: 'placeholder-0.1.0', script: const []),
      throwsArgumentError,
    );
  });

  test('each placeholder fixture drives DecisionPolicy to its intended outcome', () async {
    Future<InferenceResult> run(String name, int shots) async {
      final model = load(name);
      return policy.decide([
        for (var i = 0; i < shots; i++)
          ScoredEvidence(
            evidenceType: i == 0 ? EvidenceType.leafCloseup : EvidenceType.lesionMargin,
            scores: await model.score(input),
          ),
      ]);
    }

    expect((await run('confident_blb.json', 1)).band, ConfidenceBand.verySure);
    expect((await run('lookalike_then_margin.json', 2)).top.score, greaterThan(0.8));
    expect((await run('out_of_scope.json', 1)).abstainReason, AbstainReason.outOfScope);
  });
}
```

- [ ] **Step 4: Run it to make sure it fails**

Run: `fvm dart test test/placeholder_model_test.dart`
Expected: compile error `Undefined name 'PlaceholderModel'`.

- [ ] **Step 5: Write the interface and the placeholder**

`lib/src/diagnosis_model.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

final class ModelInput {
  const ModelInput({
    required this.imagePath,
    required this.cropId,
    required this.evidenceType,
    this.growthStageId,
  });

  final String imagePath;
  final String cropId;
  final String? growthStageId;
  final EvidenceType evidenceType;
}

abstract interface class DiagnosisModel {
  String get modelVersion;

  Future<ModelScores> score(ModelInput input);
}
```

`lib/src/placeholder_model.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import 'diagnosis_model.dart';

final class PlaceholderModel implements DiagnosisModel {
  PlaceholderModel({required this.modelVersion, required List<ModelScores> script})
      : _script = List.unmodifiable(script) {
    if (_script.isEmpty) {
      throw ArgumentError.value(script, 'script', 'must not be empty');
    }
  }

  factory PlaceholderModel.fromJson(Map<String, Object?> json) {
    final version = json['model_version']! as String;
    return PlaceholderModel(
      modelVersion: version,
      script: [
        for (final step in json['script']! as List)
          ModelScores.fromJson(step as Map<String, Object?>, modelVersion: version),
      ],
    );
  }

  @override
  final String modelVersion;
  final List<ModelScores> _script;
  var _next = 0;

  @override
  Future<ModelScores> score(ModelInput input) async {
    final scores = _script[_next % _script.length];
    _next++;
    return scores;
  }
}
```

`lib/fd_inference.dart`:

```dart
library;

export 'src/diagnosis_model.dart';
export 'src/placeholder_model.dart';
```

- [ ] **Step 6: Run the placeholder test**

Run: `fvm dart test test/placeholder_model_test.dart`
Expected: 4 tests passed

- [ ] **Step 7: Write the failing frame-quality test** — `mobile/packages/fd_inference/test/quality/frame_quality_test.dart`

```dart
import 'dart:typed_data';

import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

LumaPlane plane(int width, int height, int Function(int x, int y) value, {int? rowStride}) {
  final stride = rowStride ?? width;
  final bytes = Uint8List(stride * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      bytes[y * stride + x] = value(x, y);
    }
  }
  return LumaPlane(bytes: bytes, width: width, height: height, rowStride: stride);
}

void main() {
  test('a flat frame has zero sharpness', () {
    expect(FrameQuality.measure(plane(64, 48, (_, __) => 128)).sharpness, 0);
  });

  test('a high-contrast checkerboard is sharp', () {
    final checker = plane(64, 48, (x, y) => ((x ~/ 2) + (y ~/ 2)).isEven ? 0 : 255);
    expect(FrameQuality.measure(checker).sharpness, greaterThan(100000));
  });

  test('a saturated frame is all glare', () {
    final quality = FrameQuality.measure(plane(64, 48, (_, __) => 255));
    expect(quality.meanLuma, 255);
    expect(quality.glareFraction, 1);
  });

  test('a dark frame reads dark with no glare', () {
    final quality = FrameQuality.measure(plane(64, 48, (_, __) => 10));
    expect(quality.meanLuma, 10);
    expect(quality.glareFraction, 0);
  });

  test('row-stride padding is never sampled', () {
    expect(FrameQuality.measure(plane(64, 48, (_, __) => 128, rowStride: 80)).sharpness, 0);
  });

  test('an undersized buffer is rejected', () {
    expect(
      () => LumaPlane(bytes: Uint8List(10), width: 64, height: 48, rowStride: 64),
      throwsArgumentError,
    );
  });
}
```

- [ ] **Step 8: Run it to make sure it fails**

Run: `fvm dart test test/quality/frame_quality_test.dart`
Expected: compile error `Method not found: 'LumaPlane'`.

- [ ] **Step 9: Write `lib/src/quality/frame_quality.dart` and export it**

```dart
import 'dart:typed_data';

final class LumaPlane {
  LumaPlane({
    required this.bytes,
    required this.width,
    required this.height,
    required this.rowStride,
  }) {
    if (rowStride < width || bytes.length < rowStride * (height - 1) + width) {
      throw ArgumentError('plane buffer is smaller than width, height and rowStride imply');
    }
  }

  final Uint8List bytes;
  final int width;
  final int height;
  final int rowStride;

  int at(int x, int y) => bytes[y * rowStride + x];
}

final class FrameQuality {
  const FrameQuality({
    required this.sharpness,
    required this.meanLuma,
    required this.glareFraction,
  });

  /// Variance of the 4-neighbour Laplacian on the sampled grid.
  final double sharpness;

  /// 0–255.
  final double meanLuma;

  /// Share of sampled pixels at or above 250.
  final double glareFraction;

  static FrameQuality measure(LumaPlane plane, {int step = 2}) {
    var lapCount = 0;
    var lapSum = 0.0;
    var lapSumSq = 0.0;
    for (var y = step; y < plane.height - step; y += step) {
      for (var x = step; x < plane.width - step; x += step) {
        final laplacian = plane.at(x - step, y) +
            plane.at(x + step, y) +
            plane.at(x, y - step) +
            plane.at(x, y + step) -
            4 * plane.at(x, y);
        lapSum += laplacian;
        lapSumSq += laplacian * laplacian;
        lapCount++;
      }
    }

    var samples = 0;
    var lumaSum = 0;
    var glare = 0;
    for (var y = 0; y < plane.height; y += step) {
      for (var x = 0; x < plane.width; x += step) {
        final value = plane.at(x, y);
        lumaSum += value;
        if (value >= 250) glare++;
        samples++;
      }
    }

    final lapMean = lapCount == 0 ? 0.0 : lapSum / lapCount;
    return FrameQuality(
      sharpness: lapCount == 0 ? 0 : lapSumSq / lapCount - lapMean * lapMean,
      meanLuma: samples == 0 ? 0 : lumaSum / samples,
      glareFraction: samples == 0 ? 0 : glare / samples,
    );
  }
}
```

Add `export 'src/quality/frame_quality.dart';` to `lib/fd_inference.dart`.

- [ ] **Step 10: Run the full `fd_inference` suite and analyzer**

Run: `fvm dart test && (cd ../.. && fvm flutter analyze)`
Expected: 10 tests passed (4 placeholder, 6 frame-quality); `No issues found!`

- [ ] **Step 11: Commit**

```bash
git add mobile/packages/fd_inference/ contracts/fixtures/v1/placeholder/
git commit -m "feat(inference): DiagnosisModel interface, scripted placeholder and frame-quality math"
```

---

### Task 9: Content-pack schema v1 and the `fasol-content validate` tool

> **Status (2026-09-11): Steps 1–11 done and verified on branch `feat/t9-content-pack`; not committed (Step 12 waits for the owner).** Differences from the steps below:
> - **One more test.** The rules table promises one test per rule, but no test covered "every treatment has at least one `do_not_keys` entry". `test_treatment_without_a_do_not_warning_fails` adds it.
> - **Clearer schema errors.** Each one now names the failing field, for example `treatments/blb_standard.yaml: do_not_keys: [] should be non-empty`, and they're sorted, so the output is stable. The plan's other assertions still match.
> - **`content/pyproject.toml` was written directly** instead of through `uv init`. `uv add` then filled in the dependencies and `uv.lock`. The result is the same, with no generated boilerplate to strip.
> - **Results.**
>   - 11 tests pass: 9 validator tests and 2 CLI tests.
>   - `--flavor dev` prints `packs/fixture-rice: OK`.
>   - `--flavor prod` lists 13 errors (12 TTS placeholders and 1 fixture reviewer) and exits 1.
>   - ruff is clean, and the backend contract tests still pass (18).
> - **CI.** This change touches `content/` and `contracts/`, so the `content` job runs for the first time, and `mobile` and `backend` run too.
> - **Review gate.** The change also touches `contracts/`, a two-approval path, so the `two-approvals` check stays red until a second person approves (plan §5.3).

Phase 0 covers only **validation**. Building, ed25519 signing and file-level delta output come in Phase 1.

The v1 schema below is the Phase 0 subset. Phase 1 will add:
- quantity per area band;
- action windows;
- urgency;
- evidence policy;
- canned messages;
- `describe/rules.yaml`.

Those are additive, minor-version changes (plan §4.4), and every existing fixture must keep passing after them.

**Files:**
- Create in `contracts/content-pack/v1/`: `pack.schema.json`, `problem.schema.json`, `treatment.schema.json`
- Generate: `content/pyproject.toml`, `content/uv.lock`, `content/.python-version`, `content/src/fasol_content/__init__.py` (via `uv init`)
- Create: `content/src/fasol_content/validate.py`, `content/src/fasol_content/cli.py`
- Create the fixture pack `content/packs/fixture-rice/`:
  - `pack.yaml`
  - `problems/{bacterial_leaf_blight,brown_spot,tungro}.yaml`
  - `treatments/blb_standard.yaml`
  - `strings/bn.yaml`
  - `audio.lock`
- Test: `content/tests/test_validate.py`, `content/tests/test_cli.py`

**Interfaces:**
- Produces:
  - `fasol_content.validate.validate_pack(pack_dir: Path, flavor: str) -> list[str]`. It returns one human-readable error per problem, and an empty list means the pack is valid. `flavor` is `dev`, `staging` or `prod`.
  - CLI `uv run fasol-content validate <pack_dir> --flavor {dev,staging,prod}`. It exits 0 when the pack is valid and 1 otherwise.
- The fixture pack is **fixture content, not reviewed agronomy**. It fails `--flavor prod` by design, because its `reviewed_by` is a fixture and its audio is TTS placeholders.

**Rules enforced, one test each:**

| Rule | Why |
|---|---|
| Every string key used by problems or treatments has text in every pack language | No screen without its words |
| Every key has an `audio.lock` entry in every language | Voice on every screen (PRD §8) |
| `prod` rejects `source: tts-placeholder` audio | Pilot builds ship real recordings (plan §4.4) |
| Every treatment has `reviewed_by` + `reviewed_at`, and `prod` rejects `fixture*` reviewers | Agronomist sign-off (PRD §24) |
| A `shareable` step must be `kind: free` | No dosage travels between neighbours (PRD §10.11) |
| No free step after a purchase step | Free actions first (PRD §10.8) |
| Every `problem_id` except `healthy` / `not_rice_leaf` has a problem file | The model's labels must be explainable |
| Every treatment has at least one `do_not_keys` entry | The wrong instinct is always named (PRD §10.8) |

- [ ] **Step 1: Write the three content-pack schemas**

`contracts/content-pack/v1/pack.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content-pack:v1:pack",
  "title": "Content pack manifest (pack.yaml), v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["id", "version", "languages", "freshness_days", "min_app_version", "problem_ids"],
  "properties": {
    "id": { "type": "string", "pattern": "^[a-z0-9-]+$" },
    "version": { "type": "string", "pattern": "^[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "languages": {
      "type": "array", "minItems": 1, "uniqueItems": true,
      "items": { "type": "string", "pattern": "^[a-z]{2}(-[a-z0-9]+)?$" }
    },
    "freshness_days": { "type": "integer", "minimum": 1 },
    "min_app_version": { "type": "string", "pattern": "^[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "problem_ids": {
      "type": "array", "minItems": 1, "uniqueItems": true,
      "items": { "type": "string", "pattern": "^[a-z_]+$" }
    }
  }
}
```

`contracts/content-pack/v1/problem.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content-pack:v1:problem",
  "title": "Problem definition (problems/<id>.yaml), v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["id", "name_key", "typical_signs_keys", "look_alikes"],
  "properties": {
    "id": { "type": "string", "pattern": "^[a-z_]+$" },
    "name_key": { "$ref": "#/$defs/key" },
    "typical_signs_keys": { "type": "array", "minItems": 1, "items": { "$ref": "#/$defs/key" } },
    "look_alikes": {
      "type": "array",
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["problem_id", "why_key"],
        "properties": {
          "problem_id": { "type": "string", "pattern": "^[a-z_]+$" },
          "why_key": { "$ref": "#/$defs/key" }
        }
      }
    },
    "treatment_id": { "type": "string", "pattern": "^[a-z0-9_]+$" }
  },
  "$defs": { "key": { "type": "string", "pattern": "^[a-z0-9_]+(\\.[a-z0-9_]+)+$" } }
}
```

`contracts/content-pack/v1/treatment.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content-pack:v1:treatment",
  "title": "Treatment plan (treatments/<id>.yaml), v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["id", "problem_id", "follow_up_days", "reviewed_by", "reviewed_at", "steps", "do_not_keys"],
  "properties": {
    "id": { "type": "string", "pattern": "^[a-z0-9_]+$" },
    "problem_id": { "type": "string", "pattern": "^[a-z_]+$" },
    "follow_up_days": { "type": "integer", "minimum": 1, "maximum": 30 },
    "reviewed_by": { "type": "string", "minLength": 1 },
    "reviewed_at": { "type": "string", "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}$" },
    "steps": {
      "type": "array",
      "minItems": 1,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["key", "kind"],
        "properties": {
          "key": { "$ref": "#/$defs/key" },
          "kind": { "enum": ["free", "purchase"] },
          "shareable": { "type": "boolean" },
          "requires_worker_confirmation": { "type": "boolean" }
        }
      }
    },
    "do_not_keys": { "type": "array", "minItems": 1, "items": { "$ref": "#/$defs/key" } },
    "safety_keys": { "type": "array", "items": { "$ref": "#/$defs/key" } }
  },
  "$defs": { "key": { "type": "string", "pattern": "^[a-z0-9_]+(\\.[a-z0-9_]+)+$" } }
}
```

- [ ] **Step 2: Write the fixture pack**

`content/packs/fixture-rice/pack.yaml`:

```yaml
id: fixture-rice
version: 0.1.0
languages: [bn]
freshness_days: 180
min_app_version: 0.1.0
problem_ids: [bacterial_leaf_blight, brown_spot, tungro, healthy, not_rice_leaf]
```

`content/packs/fixture-rice/problems/bacterial_leaf_blight.yaml`:

```yaml
id: bacterial_leaf_blight
name_key: problem.blb.name
typical_signs_keys: [problem.blb.sign.margin]
look_alikes:
  - problem_id: brown_spot
    why_key: problem.blb.ruled_out.brown_spot
treatment_id: blb_standard
```

`content/packs/fixture-rice/problems/brown_spot.yaml`:

```yaml
id: brown_spot
name_key: problem.brown_spot.name
typical_signs_keys: [problem.brown_spot.sign.rings]
look_alikes: []
```

`content/packs/fixture-rice/problems/tungro.yaml`:

```yaml
id: tungro
name_key: problem.tungro.name
typical_signs_keys: [problem.tungro.sign.yellow_orange]
look_alikes: []
```

`content/packs/fixture-rice/treatments/blb_standard.yaml`. The date is quoted so that YAML keeps it as a string.

```yaml
id: blb_standard
problem_id: bacterial_leaf_blight
follow_up_days: 3
reviewed_by: fixture-not-for-release
reviewed_at: "2026-09-10"
steps:
  - key: treatment.blb.step.drain
    kind: free
    shareable: true
  - key: treatment.blb.step.remove
    kind: free
  - key: treatment.blb.step.copper
    kind: purchase
    requires_worker_confirmation: true
do_not_keys: [treatment.blb.do_not.urea]
safety_keys: [treatment.blb.safety.gloves]
```

`content/packs/fixture-rice/strings/bn.yaml`. This is fixture copy taken from the product brief's example; the agronomist replaces it in real packs.

```yaml
problem.blb.name: "ব্যাকটেরিয়াল লিফ ব্লাইট"
problem.blb.sign.margin: "পাতার কিনারা থেকে পানিভেজা দাগ, ঢেউখেলানো কিনারা"
problem.blb.ruled_out.brown_spot: "গোল দাগের মাঝে রিং নেই, তাই ব্রাউন স্পট কম সম্ভব"
problem.brown_spot.name: "ব্রাউন স্পট"
problem.brown_spot.sign.rings: "বাদামি গোল দাগ, মাঝখানে রিং"
problem.tungro.name: "টুংরো"
problem.tungro.sign.yellow_orange: "পাতা হলুদ-কমলা, গাছ খাটো"
treatment.blb.step.drain: "জমির পানি নামিয়ে ২–৩ সেমি রাখুন, নাইট্রোজেন দেওয়া বন্ধ করুন"
treatment.blb.step.remove: "জমির কিনারার সবচেয়ে আক্রান্ত গাছ তুলে নষ্ট করুন"
treatment.blb.step.copper: "৩ দিনের পরও ছড়ালে কপারযুক্ত ওষুধ লাগতে পারে — কেনার আগে কৃষি কর্মীর সাথে কথা বলুন"
treatment.blb.do_not.urea: "ইউরিয়া বাড়াবেন না — এতে রোগ দ্রুত ছড়ায়"
treatment.blb.safety.gloves: "ওষুধ দেওয়ার সময় হাতে গ্লাভস আর মুখে কাপড় রাখুন"
```

`content/packs/fixture-rice/audio.lock`. It uses one YAML anchor for the shared placeholder entry. Real entries carry the sha256 of the recording in object storage.

```yaml
_placeholder: &tts { sha256: "0000000000000000000000000000000000000000000000000000000000000000", source: tts-placeholder }
bn:
  problem.blb.name: *tts
  problem.blb.sign.margin: *tts
  problem.blb.ruled_out.brown_spot: *tts
  problem.brown_spot.name: *tts
  problem.brown_spot.sign.rings: *tts
  problem.tungro.name: *tts
  problem.tungro.sign.yellow_orange: *tts
  treatment.blb.step.drain: *tts
  treatment.blb.step.remove: *tts
  treatment.blb.step.copper: *tts
  treatment.blb.do_not.urea: *tts
  treatment.blb.safety.gloves: *tts
```

- [ ] **Step 3: Create the uv project**

```bash
mkdir -p content && cd content
uv init --package --name fasol-content --python 3.12 .
uv add pyyaml jsonschema
uv add --dev pytest ruff
```

Then:
- Make `src/fasol_content/__init__.py` an empty file.
- Replace the generated `[project.scripts]` entry with `fasol-content = "fasol_content.cli:main"`.
- Append this configuration to `content/pyproject.toml`:

```toml
[tool.pytest.ini_options]
testpaths = ["tests"]
addopts = "--import-mode=importlib"

[tool.ruff]
line-length = 100
target-version = "py312"

[tool.ruff.lint]
select = ["E", "F", "I", "UP", "B", "S"]

[tool.ruff.lint.per-file-ignores]
"tests/**" = ["S101"]
```

- [ ] **Step 4: Write the failing validator test** — `content/tests/test_validate.py`

```python
import shutil
from collections.abc import Callable
from pathlib import Path

import pytest
import yaml

from fasol_content.validate import validate_pack

FIXTURE = Path(__file__).resolve().parents[1] / "packs" / "fixture-rice"


@pytest.fixture
def pack(tmp_path: Path) -> Path:
    destination = tmp_path / "pack"
    shutil.copytree(FIXTURE, destination)
    return destination


def edit(path: Path, change: Callable[[dict], None]) -> None:
    doc = yaml.safe_load(path.read_text(encoding="utf-8"))
    change(doc)
    path.write_text(yaml.safe_dump(doc, allow_unicode=True, sort_keys=False), encoding="utf-8")


def test_fixture_pack_is_valid_for_dev(pack):
    assert validate_pack(pack, "dev") == []


def test_prod_rejects_placeholder_audio_and_fixture_reviewers(pack):
    errors = validate_pack(pack, "prod")
    assert any("tts-placeholder" in e for e in errors)
    assert any("not an agronomist sign-off" in e for e in errors)


def test_missing_audio_fails(pack):
    edit(pack / "audio.lock", lambda d: d["bn"].pop("problem.blb.name"))
    assert "audio.lock: missing bn audio for problem.blb.name" in validate_pack(pack, "dev")


def test_missing_text_fails(pack):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("problem.blb.name"))
    assert "strings/bn.yaml: missing text for problem.blb.name" in validate_pack(pack, "dev")


def test_treatment_without_agronomist_signoff_fails(pack):
    edit(pack / "treatments" / "blb_standard.yaml", lambda d: d.pop("reviewed_by"))
    assert any("'reviewed_by' is a required property" in e for e in validate_pack(pack, "dev"))


def test_shareable_purchase_step_fails(pack):
    edit(pack / "treatments" / "blb_standard.yaml", lambda d: d["steps"][2].update(shareable=True))
    assert any("step 3 is shareable but kind is purchase" in e for e in validate_pack(pack, "dev"))


def test_free_step_after_a_purchase_step_fails(pack):
    edit(pack / "treatments" / "blb_standard.yaml", lambda d: d["steps"].reverse())
    assert any("comes after a purchase step" in e for e in validate_pack(pack, "dev"))


def test_problem_without_a_definition_file_fails(pack):
    (pack / "problems" / "tungro.yaml").unlink()
    assert "problem_ids: tungro has no problems/tungro.yaml" in validate_pack(pack, "dev")
```

- [ ] **Step 5: Run it to make sure it fails**

Run: `uv run pytest tests/test_validate.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_content.validate'`

- [ ] **Step 6: Write `content/src/fasol_content/validate.py`**

```python
import json
from pathlib import Path
from typing import Any

import yaml
from jsonschema import Draft202012Validator

SCHEMA_DIR = Path(__file__).resolve().parents[3] / "contracts" / "content-pack" / "v1"
NO_PROBLEM_FILE_NEEDED = {"healthy", "not_rice_leaf"}


def validate_pack(pack_dir: Path, flavor: str) -> list[str]:
    pack = _load(pack_dir / "pack.yaml")
    problems = {p.stem: _load(p) for p in sorted((pack_dir / "problems").glob("*.yaml"))}
    treatments = {t.stem: _load(t) for t in sorted((pack_dir / "treatments").glob("*.yaml"))}

    errors = _schema_errors("pack", pack, "pack.yaml")
    for name, doc in problems.items():
        errors += _schema_errors("problem", doc, f"problems/{name}.yaml")
    for name, doc in treatments.items():
        errors += _schema_errors("treatment", doc, f"treatments/{name}.yaml")
    if errors:
        return errors

    errors += _check_problems(pack, problems, treatments)
    errors += _check_treatments(pack, treatments, flavor)
    keys = _referenced_keys(problems, treatments)
    errors += _check_strings_and_audio(pack_dir, pack, keys, flavor)
    return errors


def _load(path: Path) -> Any:
    return yaml.safe_load(path.read_text(encoding="utf-8"))


def _schema_errors(kind: str, doc: Any, where: str) -> list[str]:
    schema = json.loads((SCHEMA_DIR / f"{kind}.schema.json").read_text(encoding="utf-8"))
    return [f"{where}: {e.message}" for e in Draft202012Validator(schema).iter_errors(doc)]


def _check_problems(pack: dict, problems: dict, treatments: dict) -> list[str]:
    errors = [
        f"problem_ids: {pid} has no problems/{pid}.yaml"
        for pid in pack["problem_ids"]
        if pid not in NO_PROBLEM_FILE_NEEDED and pid not in problems
    ]
    for name, problem in problems.items():
        treatment_id = problem.get("treatment_id")
        if treatment_id and treatment_id not in treatments:
            errors.append(f"problems/{name}.yaml: treatment_id {treatment_id} has no treatment file")
    return errors


def _check_treatments(pack: dict, treatments: dict, flavor: str) -> list[str]:
    errors = []
    for name, treatment in treatments.items():
        where = f"treatments/{name}.yaml"
        if treatment["problem_id"] not in pack["problem_ids"]:
            errors.append(f"{where}: problem_id {treatment['problem_id']} is not in pack.yaml")
        if flavor == "prod" and treatment["reviewed_by"].startswith("fixture"):
            errors.append(
                f"{where}: reviewed_by {treatment['reviewed_by']!r} is not an agronomist sign-off"
            )
        seen_purchase = False
        for number, step in enumerate(treatment["steps"], start=1):
            if step.get("shareable") and step["kind"] != "free":
                errors.append(f"{where}: step {number} is shareable but kind is {step['kind']}")
            if step["kind"] == "purchase":
                seen_purchase = True
            elif seen_purchase:
                errors.append(
                    f"{where}: free step {number} comes after a purchase step (free actions first)"
                )
    return errors


def _check_strings_and_audio(pack_dir: Path, pack: dict, keys: set[str], flavor: str) -> list[str]:
    errors = []
    audio_lock = _load(pack_dir / "audio.lock") or {}
    for lang in pack["languages"]:
        strings = _load(pack_dir / "strings" / f"{lang}.yaml") or {}
        audio = audio_lock.get(lang) or {}
        for key in sorted(keys | set(strings)):
            if key not in strings:
                errors.append(f"strings/{lang}.yaml: missing text for {key}")
            entry = audio.get(key)
            if entry is None:
                errors.append(f"audio.lock: missing {lang} audio for {key}")
            elif flavor == "prod" and entry.get("source") == "tts-placeholder":
                errors.append(f"audio.lock: {lang}/{key} is a tts-placeholder (not allowed in prod)")
    return errors


def _referenced_keys(problems: dict, treatments: dict) -> set[str]:
    keys: set[str] = set()
    for problem in problems.values():
        keys.add(problem["name_key"])
        keys.update(problem["typical_signs_keys"])
        keys.update(look_alike["why_key"] for look_alike in problem["look_alikes"])
    for treatment in treatments.values():
        keys.update(step["key"] for step in treatment["steps"])
        keys.update(treatment["do_not_keys"])
        keys.update(treatment.get("safety_keys", []))
    return keys
```

- [ ] **Step 7: Run the validator test**

Run: `uv run pytest tests/test_validate.py -v`
Expected: 8 passed

- [ ] **Step 8: Write the failing CLI test** — `content/tests/test_cli.py`

```python
import shutil
from pathlib import Path

from fasol_content.cli import main

FIXTURE = Path(__file__).resolve().parents[1] / "packs" / "fixture-rice"


def test_valid_pack_exits_zero(capsys):
    assert main(["validate", str(FIXTURE), "--flavor", "dev"]) == 0
    assert "OK" in capsys.readouterr().out


def test_invalid_pack_exits_one_and_lists_errors(tmp_path, capsys):
    broken = tmp_path / "pack"
    shutil.copytree(FIXTURE, broken)
    (broken / "problems" / "tungro.yaml").unlink()
    assert main(["validate", str(broken), "--flavor", "dev"]) == 1
    assert "tungro has no problems/tungro.yaml" in capsys.readouterr().err
```

- [ ] **Step 9: Run it to make sure it fails**

Run: `uv run pytest tests/test_cli.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'fasol_content.cli'`

- [ ] **Step 10: Write `content/src/fasol_content/cli.py`**

```python
import argparse
import sys
from pathlib import Path

from fasol_content.validate import validate_pack


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="fasol-content")
    commands = parser.add_subparsers(dest="command", required=True)
    validate = commands.add_parser("validate", help="validate a content pack")
    validate.add_argument("pack_dir", type=Path)
    validate.add_argument("--flavor", choices=["dev", "staging", "prod"], default="dev")
    args = parser.parse_args(argv)

    errors = validate_pack(args.pack_dir, args.flavor)
    for error in errors:
        print(f"ERROR {error}", file=sys.stderr)
    print(f"{args.pack_dir}: {'OK' if not errors else f'{len(errors)} error(s)'}")
    return 1 if errors else 0
```

- [ ] **Step 11: Run the content suite, the CLI and lint**

Run:
```bash
uv sync
uv run pytest -v
uv run fasol-content validate packs/fixture-rice --flavor dev
uv run fasol-content validate packs/fixture-rice --flavor prod; echo "prod exit=$?"
uv run ruff check . && uv run ruff format --check .
```

Expected:
- 10 passed.
- The dev run prints `packs/fixture-rice: OK`.
- The prod run lists 13 errors (12 TTS placeholders + 1 fixture reviewer) and prints `prod exit=1`.
- ruff is clean.

- [ ] **Step 12: Commit**

```bash
git add contracts/content-pack/ content/
git commit -m "feat(content): content-pack schema v1 and validator enforcing audio, sign-off and free-first rules"
```

---

### Task 10: `fd_data` push client and the Phase 0 exit test

> **Amendment-01 rev 2:** `SyncPushClient` implements a `SyncGateway` port declared in `fd_application` (`lib/src/sync/ports/`). Declare the `ModelRegistry` port here too; it moved from Task 8 because `DiagnoseEvidence` is its first caller. `ModelRegistry.forVersion(modelVersion)` returns the model and the `Calibration` from the same pack. Add the `DiagnoseEvidence` and `PushPendingEvents` use cases to `fd_application`, with fake-based tests. The exit test drives `HandleCaseCommand`, `DiagnoseEvidence` and `PushPendingEvents` wired to the real adapters. Adapters may be dev dependencies of the test, so `fd_data`'s runtime dependencies stay `fd_domain`, `fd_application` and `http`. `CaseEvent.create` now takes typed identifiers and a `CaseEventType` (Task 6b).
>
> **Status (2026-09-11): Steps 1–9 done and verified on branch `feat/t10-exit-test`, and Step 10's suites pass. Not committed; the commit waits for the owner. The Phase 0 exit criterion passes.** How the amendment came out:
> - **Ports.**
>   - `SyncGateway` lives in `fd_application/lib/src/sync/ports/`, with `AcceptedEvent`, `RejectedEvent`, `PushResult` and `SyncFailure`. A new `EventOutbox` port sits beside it, with `pending`, `markAccepted` and `deadLetter`.
>   - `ModelRegistry` lives in `lib/src/diagnosis/ports/`, with `InstalledModel`, `activeVersion` and `forVersion`.
>   - `SyncPushClient` implements `SyncGateway`. A non-200 answer becomes `SyncPushException`, and a network error becomes `SyncFailure`, so no transport exception reaches a use case.
> - **`DiagnoseEvidence`.**
>   - It scores one photo with the case's pinned model and that model pack's calibration, decides with `DecisionPolicy`, and appends `evidence_added` plus `inference_recorded`. The `inference_recorded` payload is the inference-contract JSON.
>   - A photo type the pack doesn't mark as model-eligible is recorded but not scored.
>   - Combining a photo with the case's earlier photos needs their raw scores stored, so it waits for the Phase 2 evidence loop.
> - **`PushPendingEvents`.** It sends at most 200 events per push. Accepted events leave the outbox. Permanent rejections are dead-lettered, and retryable ones stay pending. A `SyncFailure` becomes the `SyncUnavailable` outcome.
> - **Also changed.**
>   - `HandleCaseCommand` pins the active model version on `case_opened`, and later events keep it (plan §3.2).
>   - `CaseRules` gains `modelEligible`, which defaults to no types.
>   - The in-memory stand-ins moved to `package:fd_application/testing.dart`, so the exit test can reuse them. The drift store is Phase 1.
> - **Exit test.** Steps 7 and 8, as run:
>   - Step 7: with the backend stopped, the push comes back as `SyncUnavailable`.
>   - Step 8: against the live backend, the test opens a case, diagnoses one leaf photo with `PlaceholderModel` (very sure), and pushes through `PushPendingEvents`: 3 events accepted, none rejected. It then re-pushes the same events directly: every one is a duplicate with the same `server_seq`.
> - **Step 9, in Postgres.** `case_opened`, `evidence_added` and `inference_recorded` sit at consecutive `server_seq` values, each with `model_version` `placeholder-0.1.0`. There are also three `cases.event_accepted` outbox rows. There is no `diagnosis_presented` event: showing the result is a UI command that arrives in Phase 1.
> - **Results.**
>   - `fd_domain`: 68 tests pass.
>   - `fd_application`: 21 tests pass.
>   - `fd_inference`: 10 tests pass.
>   - `fd_data`: 3 unit tests and 1 integration test pass.
>   - `check_layers` reports OK, and `flutter analyze` is clean.

This task is the **Phase 0 exit criterion** (plan §12). It shows the whole path working through the frozen contracts:
1. A device-side Dart client builds a case.
2. It scores the case with `PlaceholderModel`.
3. It decides the result with `DecisionPolicy`.
4. It pushes the events to the real local backend.
5. It pushes the same events again, and every one comes back as a duplicate with the same `server_seq`.

Phase 1 builds the drift outbox and background sync on top of `SyncPushClient`.

**Files:**
- Create:
  - `mobile/packages/fd_data/lib/fd_data.dart`
  - `mobile/packages/fd_data/lib/src/sync/push_client.dart`
  - `mobile/packages/fd_data/dart_test.yaml`
- Test:
  - `mobile/packages/fd_data/test/sync/push_client_test.dart`
  - `mobile/packages/fd_data/test/p0_exit_test.dart` (tag `integration`)

**Interfaces:**
- Consumes:
  - from Task 6: `CaseEvent`, `CaseEvent.create`, `toEnvelopeJson`;
  - from Tasks 7–8: `DecisionPolicy`, `PlaceholderModel`;
  - from Task 5: `POST /v1/sync/push`;
  - from Task 4: the `push-response/valid/mixed.json` fixture.
- Produces (exported from `package:fd_data/fd_data.dart`):
  - `final class AcceptedEvent({required String eventId, required int serverSeq, required bool duplicate})`
  - `final class RejectedEvent({required String eventId, required String reason, required bool retryable})`
  - `final class PushResult({required List<AcceptedEvent> accepted, required List<RejectedEvent> rejected})`
  - `final class SyncPushException(int statusCode, String body) implements Exception`
  - `final class SyncPushClient({required Uri baseUrl, required http.Client httpClient, required Map<String, String> authHeaders})`, with `Future<PushResult> push({required String deviceId, required List<CaseEvent> events})`
- Boundary: `fd_data` depends on `fd_domain` at runtime. `fd_inference` and `uuid` are **dev** dependencies, used only by the exit test (plan §3.1).

- [ ] **Step 1: Add dependencies and declare the integration tag**

```bash
cd mobile/packages/fd_data
fvm dart pub add http 'fd_domain:{"path":"../fd_domain"}'
fvm dart pub add dev:uuid 'dev:fd_inference:{"path":"../fd_inference"}'
```

`mobile/packages/fd_data/dart_test.yaml`:

```yaml
tags:
  integration: {}
```

- [ ] **Step 2: Write the failing client test** — `mobile/packages/fd_data/test/sync/push_client_test.dart`

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _fixtures = '../../../contracts/fixtures/v1';

CaseEvent fixtureEvent() => CaseEvent.fromJson(
      jsonDecode(File('$_fixtures/events/valid/case_opened.json').readAsStringSync())
          as Map<String, Object?>,
    );

void main() {
  test('posts contract envelopes with auth headers and parses the contract response', () async {
    late http.Request sent;
    final client = SyncPushClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response(
          File('$_fixtures/push-response/valid/mixed.json').readAsStringSync(),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      authHeaders: {'X-Dev-Device-Id': 'device-1'},
    );
    final event = fixtureEvent();

    final result = await client.push(deviceId: event.deviceId, events: [event]);

    expect(sent.method, 'POST');
    expect(sent.url.path, '/v1/sync/push');
    expect(sent.headers['X-Dev-Device-Id'], 'device-1');
    final body = jsonDecode(sent.body) as Map<String, Object?>;
    expect(body['device_id'], event.deviceId);
    expect(body['events'], [event.toEnvelopeJson()]);
    expect([for (final a in result.accepted) a.serverSeq], [41, 17]);
    expect(result.accepted.last.duplicate, isTrue);
    expect(result.rejected.single.reason, 'conflict');
    expect(result.rejected.single.retryable, isFalse);
  });

  test('a non-200 answer raises SyncPushException carrying the status code', () async {
    final client = SyncPushClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient((_) async => http.Response('device enrolment required', 401)),
      authHeaders: const {},
    );
    final event = fixtureEvent();

    await expectLater(
      client.push(deviceId: event.deviceId, events: [event]),
      throwsA(isA<SyncPushException>().having((e) => e.statusCode, 'statusCode', 401)),
    );
  });
}
```

- [ ] **Step 3: Run it to make sure it fails**

Run: `fvm dart test test/sync/push_client_test.dart`
Expected: compile error `Undefined name 'SyncPushClient'`.

- [ ] **Step 4: Write `lib/src/sync/push_client.dart` and export it**

```dart
import 'dart:convert';

import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;

final class AcceptedEvent {
  const AcceptedEvent({required this.eventId, required this.serverSeq, required this.duplicate});

  final String eventId;
  final int serverSeq;
  final bool duplicate;
}

final class RejectedEvent {
  const RejectedEvent({required this.eventId, required this.reason, required this.retryable});

  final String eventId;
  final String reason;
  final bool retryable;
}

final class PushResult {
  const PushResult({required this.accepted, required this.rejected});

  final List<AcceptedEvent> accepted;
  final List<RejectedEvent> rejected;
}

final class SyncPushException implements Exception {
  const SyncPushException(this.statusCode, this.body);

  final int statusCode;
  final String body;

  @override
  String toString() => 'SyncPushException($statusCode): $body';
}

final class SyncPushClient {
  SyncPushClient({
    required this.baseUrl,
    required http.Client httpClient,
    required Map<String, String> authHeaders,
  })  : _http = httpClient,
        _authHeaders = Map.unmodifiable(authHeaders);

  final Uri baseUrl;
  final http.Client _http;
  final Map<String, String> _authHeaders;

  Future<PushResult> push({required String deviceId, required List<CaseEvent> events}) async {
    final response = await _http.post(
      baseUrl.resolve('/v1/sync/push'),
      headers: {'content-type': 'application/json', ..._authHeaders},
      body: jsonEncode({
        'device_id': deviceId,
        'events': [for (final e in events) e.toEnvelopeJson()],
      }),
    );
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode != 200) {
      throw SyncPushException(response.statusCode, text);
    }
    final json = jsonDecode(text) as Map<String, Object?>;
    return PushResult(
      accepted: [
        for (final a in (json['accepted']! as List).cast<Map<String, Object?>>())
          AcceptedEvent(
            eventId: a['event_id']! as String,
            serverSeq: a['server_seq']! as int,
            duplicate: a['duplicate']! as bool,
          ),
      ],
      rejected: [
        for (final r in (json['rejected']! as List).cast<Map<String, Object?>>())
          RejectedEvent(
            eventId: r['event_id']! as String,
            reason: r['reason']! as String,
            retryable: r['retryable']! as bool,
          ),
      ],
    );
  }
}
```

`lib/fd_data.dart`:

```dart
library;

export 'src/sync/push_client.dart';
```

- [ ] **Step 5: Run the client test**

Run: `fvm dart test test/sync/push_client_test.dart`
Expected: 2 tests passed

- [ ] **Step 6: Write the exit test** — `mobile/packages/fd_data/test/p0_exit_test.dart`

```dart
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

void main() {
  test('Phase 0 exit: a placeholder-scored case reaches the backend, idempotently', () async {
    final baseUrl = Uri.parse(Platform.environment['FASOL_API_URL'] ?? 'http://localhost:8000');
    const uuid = Uuid();
    final organizationId = uuid.v7();
    final deviceId = uuid.v7();
    final caseId = uuid.v7();
    final profileId = uuid.v7();
    const contentVersion = 'fixture-rice@0.1.0';

    final model = PlaceholderModel.fromJson(
      jsonDecode(
        File('../../../contracts/fixtures/v1/placeholder/confident_blb.json').readAsStringSync(),
      ) as Map<String, Object?>,
    );
    final scores = await model.score(
      const ModelInput(imagePath: 'leaf.jpg', cropId: 'rice', evidenceType: EvidenceType.leafCloseup),
    );
    const policy = DecisionPolicy(
      calibration: Calibration(temperature: 1, defaultFloor: 0.5, verySureAt: 0.85, fairlySureAt: 0.65),
      modelEligible: {EvidenceType.leafCloseup},
      contentVersion: contentVersion,
    );
    final result = policy.decide([ScoredEvidence(evidenceType: EvidenceType.leafCloseup, scores: scores)]);

    var seq = 0;
    CaseEvent event(String type, Map<String, Object?> payload) => CaseEvent.create(
          eventId: uuid.v7(),
          caseId: caseId,
          profileId: profileId,
          organizationId: organizationId,
          deviceId: deviceId,
          deviceSeq: ++seq,
          type: type,
          deviceTime: DateTime.now().toUtc(),
          contentVersion: contentVersion,
          modelVersion: model.modelVersion,
          payload: payload,
        );

    final events = [
      event('case_opened', {'crop_id': 'rice', 'union_id': 'fixture-union'}),
      event('evidence_added', {'evidence_type': EvidenceType.leafCloseup.wire}),
      event('inference_recorded', result.toJson()),
      event('diagnosis_presented', {'problem_id': result.top.problemId, 'band': result.band.wire}),
    ];
    final client = SyncPushClient(
      baseUrl: baseUrl,
      httpClient: http.Client(),
      authHeaders: {'X-Dev-Device-Id': deviceId, 'X-Dev-Org-Id': organizationId},
    );

    final first = await client.push(deviceId: deviceId, events: events);
    expect(first.rejected, isEmpty);
    expect([for (final a in first.accepted) a.duplicate], everyElement(isFalse));

    final second = await client.push(deviceId: deviceId, events: events);
    expect([for (final a in second.accepted) a.duplicate], everyElement(isTrue));
    expect(
      [for (final a in second.accepted) a.serverSeq],
      [for (final a in first.accepted) a.serverSeq],
    );
  });
}
```

- [ ] **Step 7: Run it with the backend stopped, to see it fail for the right reason**

Run: `fvm dart test -t integration test/p0_exit_test.dart`
Expected: FAIL with `ClientException ... Connection refused` (the backend isn't running yet).

- [ ] **Step 8: Start the backend and run the exit test**

In a second terminal at the repo root, run `make up && make migrate && FASOL_ENV=local make api`. Then, back in `mobile/packages/fd_data`:

Run: `fvm dart test -t integration test/p0_exit_test.dart`
Expected: 1 test passed.

- [ ] **Step 9: Confirm the rows landed in Postgres**

Run: `docker compose -f infra/docker-compose.yml exec db psql -U fasol_owner -d fasol -c "SELECT type, server_seq FROM cases.case_events ORDER BY server_seq DESC LIMIT 4"`
Expected: `diagnosis_presented`, `inference_recorded`, `evidence_added`, `case_opened`, with consecutive `server_seq` values. `fasol_owner` is the image's superuser, so row-level security doesn't hide rows from it.

- [ ] **Step 10: Run the mobile suites excluding integration, then commit**

Run: `cd ../.. && fvm flutter analyze && for p in packages/*; do find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue; (cd "$p" && fvm dart test -x integration) || exit 1; done`
Expected: `No issues found!`; `fd_domain` (30), `fd_inference` (10) and `fd_data` (2) pass. `fd_content` has no tests yet and is skipped, because `dart test` exits non-zero when a package has no tests.

```bash
git add mobile/packages/fd_data/
git commit -m "feat(data): sync push client and Phase 0 end-to-end exit test"
```

---

### Task 11: CI — one workflow with an aggregate `ci-ok`, and a two-approval review gate

> **Amendment-01 rev 2:** add an `architecture` job to `ci.yml` and include it in `ci-ok`. It runs `cd backend && uv run lint-imports`, then `cd mobile && fvm dart run tool/check_layers.dart && fvm dart test test/check_layers_test.dart`. The `mobile` job runs the tests of every workspace member, including `fd_application`. `fd_ui_kit` and `fd_farmer_ui` have no `test/` folder until Phase 1, so skip them in `flutter test` until then.
>
> **Status (2026-09-11): Steps 1–8 done on branch `feat/t11-ci`; not committed (Step 9 waits for the owner).** Differences from the steps below:
> - **Two more jobs feed `ci-ok`.**
>   - `architecture` runs `uv run lint-imports` in `backend/`, then `dart run tool/check_layers.dart` and its test in `mobile/` (amendment §6).
>   - `e2e` runs the Phase 0 exit test against a Postgres service and a uvicorn backend on a clean runner. That is the second machine the Phase 0 exit checklist asks for.
> - **Path filters.** A change to `ci.yml` itself also counts as `mobile` and `backend`, so edits to CI run the jobs they define. `content` still waits for `content/` to exist (Task 9).
> - **`flutter analyze packages apps tool test`** names its targets. The root `analysis_options.yaml` excludes `apps/**` and `packages/**`, so a bare `flutter analyze` might not reach them.
> - **`pr-title`** also accepts the `application` scope, which Task 6b's commits use.
> - **Step 8 pins each action to its current major, by commit SHA:** checkout v7.0.1, paths-filter v4.0.3, flutter-action v2.23.0, setup-uv v10.1.0 and action-semantic-pull-request v6.1.1. Every input used here exists in those versions.
> - **Step 7 ran through `uvx`** (`actionlint-py`, `shellcheck-py`) instead of `brew install`. The gate test prints 5 `ok`. `actionlint`, which includes shellcheck on the inline `run:` scripts, exits 0, and so does `shellcheck` on every `.sh`.
> - **The workflows first run on this branch's pull request**, not in Task 13. GitHub Actions already runs on the personal-account repo. Task 13's ruleset will require the same two checks: `ci-ok` and `two-approvals`.

The design follows plan §9. One `ci.yml` holds path-filtered jobs, and a single aggregate `ci-ok` job is the only required check, so skipped jobs never hang a PR. The second approval on sensitive paths lives in its own `review-gate.yml`, because branch rulesets can't count approvals per path.

The emulator nightly, the release job (AAB, bundletool size, 16 KB check, signing) and the content preview artifact are added in Phase 1, once there is an app to build.

**Files:**
- Create:
  - `.github/workflows/ci.yml`
  - `.github/workflows/review-gate.yml`
  - `.github/scripts/two_approvals.sh`
  - `.github/dependabot.yml`
  - `.github/pull_request_template.md`
- Test: `.github/scripts/test_two_approvals.sh`

**Interfaces:**
- Produces:
  - required status check contexts `ci-ok` and `two-approvals`, which Task 13's ruleset references;
  - `two_approvals.sh <owner/repo> <pr-number>`. It exits 0 if no sensitive path is touched, or if at least 2 distinct people currently approve. Otherwise it exits 1.

- [ ] **Step 1: Write the failing gate test** — `.github/scripts/test_two_approvals.sh`

```bash
#!/usr/bin/env bash
# Exercises two_approvals.sh against a fake `gh` that serves canned PR files and reviews.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bin=$(mktemp -d)
trap 'rm -rf "$bin"' EXIT

cat > "$bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$2" in
  */files) printf '%s' "$FAKE_FILES" | jq -r '.[].filename' ;;
  */reviews) printf '%s' "$FAKE_REVIEWS" ;;
esac
EOF
chmod +x "$bin/gh"

fail=0
check() {
  local name=$1 files=$2 reviews=$3 want=$4 got
  if FAKE_FILES=$files FAKE_REVIEWS=$reviews PATH="$bin:$PATH" "$here/two_approvals.sh" o/r 1 >/dev/null; then got=0; else got=1; fi
  if [ "$got" = "$want" ]; then echo "ok    $name"; else echo "FAIL  $name (exit $got, want $want)"; fail=1; fi
}

docs='[{"filename":"README.md"}]'
contract='[{"filename":"contracts/events/v1/event-envelope.schema.json"}]'
one='[{"user":{"login":"a"},"state":"APPROVED"}]'
two='[{"user":{"login":"a"},"state":"APPROVED"},{"user":{"login":"b"},"state":"APPROVED"}]'
same_twice='[{"user":{"login":"a"},"state":"APPROVED"},{"user":{"login":"a"},"state":"APPROVED"}]'
withdrawn='[{"user":{"login":"a"},"state":"APPROVED"},{"user":{"login":"b"},"state":"APPROVED"},{"user":{"login":"b"},"state":"CHANGES_REQUESTED"}]'

check "non-sensitive PR passes with one approval"   "$docs"     "$one"        0
check "contract PR fails with one approval"         "$contract" "$one"        1
check "contract PR passes with two people"          "$contract" "$two"        0
check "the same person twice counts once"           "$contract" "$same_twice" 1
check "a later change request withdraws approval"   "$contract" "$withdrawn"  1
exit $fail
```

- [ ] **Step 2: Run it to make sure it fails**

Run: `chmod +x .github/scripts/test_two_approvals.sh && .github/scripts/test_two_approvals.sh`
Expected: every case prints `FAIL`, because `two_approvals.sh` doesn't exist yet. The script then exits 1.

- [ ] **Step 3: Write `.github/scripts/two_approvals.sh`**

```bash
#!/usr/bin/env bash
# Sensitive paths need a second approval (plan §5.3); rulesets cannot count approvals per path.
set -euo pipefail
repo=$1
pr=$2
sensitive='^(contracts/|backend/alembic/|mobile/packages/fd_data/lib/src/(db|sync)/|mobile/packages/fd_domain/lib/src/(decision|dosage)/)'

if ! gh api "repos/$repo/pulls/$pr/files" --paginate --jq '.[].filename' | grep -Eq "$sensitive"; then
  echo "no sensitive paths touched: one approval is enough"
  exit 0
fi

approvals=$(gh api "repos/$repo/pulls/$pr/reviews" --paginate \
  | jq -s 'add | map(select(.state != "COMMENTED")) | group_by(.user.login)
           | map(last) | map(select(.state == "APPROVED")) | length')
echo "sensitive paths touched; distinct current approvals: $approvals"
[ "$approvals" -ge 2 ]
```

- [ ] **Step 4: Run the gate test**

Run: `chmod +x .github/scripts/two_approvals.sh && .github/scripts/test_two_approvals.sh`
Expected: 5 lines of `ok`, exit 0.

- [ ] **Step 5: Write `.github/workflows/ci.yml`**

```yaml
name: ci

on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true

jobs:
  changes:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      pull-requests: read
    outputs:
      mobile: ${{ steps.filter.outputs.mobile }}
      backend: ${{ steps.filter.outputs.backend }}
      content: ${{ steps.filter.outputs.content }}
      tooling: ${{ steps.filter.outputs.tooling }}
    steps:
      - uses: actions/checkout@v4
      - id: filter
        uses: dorny/paths-filter@v3
        with:
          filters: |
            mobile: ['mobile/**', 'contracts/**', '.fvmrc']
            backend: ['backend/**', 'contracts/**', 'infra/db/**']
            content: ['content/**', 'contracts/content-pack/**']
            tooling: ['.github/**', 'scripts/**']

  mobile:
    needs: changes
    if: needs.changes.outputs.mobile == 'true'
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: mobile
    steps:
      - uses: actions/checkout@v4
      - id: fvm
        working-directory: .
        run: echo "flutter=$(jq -r .flutter .fvmrc)" >> "$GITHUB_OUTPUT"
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: ${{ steps.fvm.outputs.flutter }}
          channel: stable
          cache: true
      - run: flutter pub get
      - run: dart format --output=none --set-exit-if-changed .
      - run: flutter analyze
      - name: unit tests (pure Dart packages, integration excluded)
        run: |
          for p in packages/*; do
            find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue
            (cd "$p" && dart test -x integration) || exit 1
          done
      - run: flutter test
        working-directory: mobile/apps/farmer_app

  backend:
    needs: changes
    if: needs.changes.outputs.backend == 'true'
    runs-on: ubuntu-latest
    services:
      db:
        image: postgis/postgis:16-3.4
        env:
          POSTGRES_USER: fasol_owner
          POSTGRES_PASSWORD: "fasol_owner_local"
          POSTGRES_DB: fasol
        ports: ["5432:5432"]
        options: >-
          --health-cmd "pg_isready -U fasol_owner -d fasol"
          --health-interval 5s --health-retries 20
    defaults:
      run:
        working-directory: backend
    steps:
      - uses: actions/checkout@v4
      - uses: astral-sh/setup-uv@v6
      - run: uv sync --locked
      - run: uv run ruff check . && uv run ruff format --check .
      - name: create the runtime role
        run: psql "postgresql://fasol_owner:fasol_owner_local@localhost:5432/fasol" -f ../infra/db/init/01-roles.sql
      - name: migrations round-trip
        run: uv run alembic upgrade head && uv run alembic downgrade -1 && uv run alembic upgrade head
      - run: uv run pytest
      - name: contracts/openapi.json is up to date
        run: uv run fasol-openapi > ../contracts/openapi.json && git diff --exit-code ../contracts/openapi.json
      - run: uv run pip-audit

  content:
    needs: changes
    if: needs.changes.outputs.content == 'true'
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: content
    steps:
      - uses: actions/checkout@v4
      - uses: astral-sh/setup-uv@v6
      - run: uv sync --locked
      - run: uv run ruff check . && uv run ruff format --check .
      - run: uv run pytest
      - name: validate every pack (dev flavor)
        run: for p in packs/*/; do uv run fasol-content validate "$p" --flavor dev || exit 1; done

  tooling:
    needs: changes
    if: needs.changes.outputs.tooling == 'true'
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: shellcheck .github/scripts/*.sh scripts/*.sh
      - run: .github/scripts/test_two_approvals.sh

  pr-title:
    if: github.event_name == 'pull_request'
    runs-on: ubuntu-latest
    permissions:
      pull-requests: read
    steps:
      - uses: amannn/action-semantic-pull-request@v5
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        with:
          scopes: |
            app
            domain
            inference
            data
            content
            backend
            contracts
            ml
            infra

  ci-ok:
    if: always()
    needs: [changes, mobile, backend, content, tooling, pr-title]
    runs-on: ubuntu-latest
    steps:
      - name: every job succeeded or was skipped
        env:
          RESULTS: ${{ toJSON(needs.*.result) }}
        run: |
          echo "$RESULTS"
          echo "$RESULTS" | jq -e 'all(. == "success" or . == "skipped")'
```

- [ ] **Step 6: Write `.github/workflows/review-gate.yml`, `.github/dependabot.yml` and `.github/pull_request_template.md`**

```yaml
name: review-gate

on:
  pull_request:
    types: [opened, synchronize, reopened]
  pull_request_review:
    types: [submitted, dismissed]

permissions:
  contents: read
  pull-requests: read

jobs:
  two-approvals:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - env:
          GH_TOKEN: ${{ github.token }}
        run: .github/scripts/two_approvals.sh "${{ github.repository }}" "${{ github.event.pull_request.number }}"
```

```yaml
version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
    schedule:
      interval: weekly
```

```markdown
## What and why

## Definition of Done (plan §9)
- [ ] Works offline
- [ ] Bangla text **and** audio for every new string (TTS placeholder only in dev/staging)
- [ ] Empty, loading, error, offline and stale states handled
- [ ] Tested on a low-end phone (name the device)
- [ ] Migration written and reversible (if the schema changed)
- [ ] Logged and instrumented
- [ ] Contract fixtures pass (contracts touched → two approvals)
- [ ] Agronomist reviewed any agronomic copy
```

- [ ] **Step 7: Lint the workflows and scripts locally**

Run: `brew install actionlint shellcheck && actionlint && shellcheck .github/scripts/*.sh scripts/*.sh`
Expected: no output from either tool, exit 0.

- [ ] **Step 8: Pin every third-party action to a commit SHA**

Run:
```bash
for a in actions/checkout@v4 dorny/paths-filter@v3 subosito/flutter-action@v2 astral-sh/setup-uv@v6 amannn/action-semantic-pull-request@v5; do
  echo "$a -> $(gh api "repos/${a%@*}/commits/${a#*@}" --jq .sha)"
done
```

Then replace each `uses: owner/repo@vN` with `uses: owner/repo@<sha> # vN`.

If `gh api` returns `404` for a tag, that major version no longer exists. Take the current major from the action's GitHub releases page and resolve it the same way. Dependabot keeps the SHAs current afterwards.

Re-run `actionlint` after editing.

- [ ] **Step 9: Commit**

```bash
git add .github/
git commit -m "chore(infra): CI with aggregate ci-ok check and two-approval review gate"
```

The workflows run for the first time when the repo is pushed in Task 13. That task's Step 6 verifies both checks report on a real PR.

---

### Task 12: ADRs 0001–0009

> **Amendment-01 rev 2:** also write `decisions/0010-clean-architecture.md`, recording amendment-01 rev 2: context from §1, decision from §2–§4, consequences from §7–§8.
>
> **Status (2026-09-11): Steps 1–2 done on branch `feat/t12-adrs`; not committed (Step 3 waits for the owner).** Differences from the steps below:
> - **Ten ADRs, not nine.** ADR-0010 records amendment-01 rev 2, together with how it was built in Tasks 6b, 5, 10 and 11.
> - **Written against what exists.** Where later tasks built something, the ADR says so. Examples: `DecisionPolicy` in Task 7, sync ingest and the outbox in Task 5, the no-GPS test, and the `ci-ok` / `two-approvals` checks in Task 11. Work not done yet says where it lands: the validator in Task 9, the spike results in Task 14, the drift adapter in Phase 1.
> - **ADR-0003's consequences** add that a stack of dependent PRs merges with rebase or a merge commit, not squash.
> - **ADR-0002** carries an empty `## Spike results (week 2)` table, one row per spike, for Task 14 to fill in.
> - **`decisions/README.md`** indexes the ADRs, and `plan.md` §1 links to it. The vault requires an inbound link for every new note.
> - **Step 2 counts `decisions/0*.md`**, so the README isn't included: 10 files, all with a `Status: accepted` line.

These record the decisions in the approved plan so the team can find them without reading the whole plan. ADR-0002 gets its spike results added in Task 14.

**Files:**
- Create: `decisions/0001-monorepo-layout.md` through `decisions/0009-privacy-controls.md` (nine files)

**Interfaces:**
- Produces ADR numbers that code comments, PRs and later plans cite ("see ADR-0005").

Every ADR uses this frame:

```markdown
# NNNN — <title>

- Status: accepted (2026-09-10)
- Source: proposals/active/farmer-app-mvp/plan.md §<section>

## Context
## Decision
## Consequences
```

- [ ] **Step 1: Write the nine ADRs, each with the content below**

| File | Context | Decision | Consequences |
|---|---|---|---|
| `0001-monorepo-layout.md` (plan §5.1, D8) | Four toolchains (Flutter, FastAPI, content tooling, ML) share frozen contracts. The vault requires one git repo per project. | One repo at the project root with `mobile/`, `backend/`, `content/`, `contracts/`, `ml/`, `infra/`. Vault docs (`raw/`, `proposals/`, `decisions/`, `wiki/`, `CLAUDE.md`, `Project_Status.md`) are committed; `log.md`, `.obsidian/` and session files are ignored. Each toolchain keeps its native test layout instead of the silo's `src/` + `tests/`. | A contract change and both of its implementations land in one PR. CI is path-filtered. This deviates from the silo convention on purpose. |
| `0002-flutter-with-native-escape-hatch.md` (plan D1, §11) | Arch doc §11 recommends Kotlin for camera, background work, on-device ML and low-end performance. The owner chose Flutter. | Flutter 3.41.7 for all UI and flows; domain logic in pure-Dart packages. A native Kotlin plugin, behind a Dart interface, is written **only** when a spike misses its criterion. | Add the section `## Spike results (week 2)` with columns Spike · Measured · Pass? · Decision, one row per S1–S6; Task 14 fills it in. The Kotlin-capable engineer's time is budgeted for background sync and notifications first. |
| `0003-trunk-based-git.md` (plan §5.2) | Arch doc §13 says "PR into `develop`". The plan already requires feature flags and fortnightly pilot releases. | Trunk-based: protected `main`, short-lived branches, squash merge, release branches `release/app-0.N`, fixes land on `main` first and are cherry-picked. | There is no `develop` branch. Unfinished work ships dark behind flags. |
| `0004-inference-contract-and-decision-policy.md` (plan §3.2, §4.1) | The PRD requires ranked candidates, an abstain flag and a model version. The reviewers found the abstain rule living in two places. | The model returns raw `ModelScores` only. `DecisionPolicy` (in `fd_domain`) produces the PRD's `InferenceResult` per case: model-eligible evidence only, one model version, calibration from the model pack. | Swapping placeholder → trained model is a pack change. Floors are configuration. The `band` and `content_version` fields are added to the PRD shape (PRD amendment 5). |
| `0005-case-event-log-and-sync-v1.md` (plan §4.2–4.3) | Offline-first, shared phones, clock skew, retries. | Append-only events with client UUIDs. Ordering uses `server_seq`, then `device_seq`, never `device_time`. Push is idempotent on `event_id` and compares hashes: same id + different hash = permanent conflict. Server-authored events are never pushed back. Consent is append-only and revocation wins. | Projections can be rebuilt at any time. The dead-letter state arrives in Phase 1 so one bad record can't block the outbox. The app DB role can't UPDATE or DELETE events. |
| `0006-content-and-model-pack-format-v1.md` (plan §4.4, §5.5) | Agronomy changes weekly; audio must exist for every string; binaries bloat git. | YAML sources plus sha256 lock files in git, with binaries in object storage (no Git LFS). The validator enforces audio completeness, agronomist sign-off, free-first steps and share safety. Calibration travels in the model pack. Both pack types use semver. | An agronomist correction is a pack release, not an app release. Signing and file-level deltas arrive in Phase 1. |
| `0007-review-page-instead-of-console.md` (plan D2, §6.3) | The MVP cuts the field worker console, but the escalation promise must still be kept. | A server-rendered, phone-friendly review page. Reply kinds: pack diagnosis, voice reply or canned audio. Overrides need a mandatory reason. It also covers chemical-step confirmation, visit scheduling, a blind-review sample and alert approval. Routing is by union, with an SLA fallback. | Overrides come from escalated cases only, which the blind-review sample corrects. The console is the first post-MVP increment. |
| `0008-pilot-is-first-production-cohort.md` (plan §8.5) | A separate pilot applicationId would force a reinstall and data loss when moving to production. | Backend environments are `local` → `staging` → `production`. The pilot runs the `prod` flavor on Play's closed testing track, on the final applicationId. | This deviates from the arch doc's four-environment list. The applicationId (A11) must be final before the week-6 internal-track release. |
| `0009-privacy-controls.md` (plan §6.2) | Farmer data, shared handsets, village-scale re-identification risk. | Union-level location only (no GPS columns, enforced by a test). No published count below k = 5. Consent withdrawal hard-deletes or crypto-shreds media and revokes dataset rows. Faces are blurred before dataset export. Reviewers are scoped to their unions, with an audit log from Phase 2. | Retention periods (N8) and the legal basis / hosting region (A8) must be decided before any real farmer data arrives. |

- [ ] **Step 2: Verify**

Run: `ls decisions/*.md | wc -l && grep -L "Status: accepted" decisions/*.md`
Expected: `9`, and the `grep -L` prints nothing (every ADR carries its status line).

- [ ] **Step 3: Commit**

```bash
git add decisions/
git commit -m "docs(infra): ADRs 0001-0009 recording the approved plan decisions"
```

---

### Task 13: GitHub org, remote, CODEOWNERS and rulesets (owner runs)

> **Amendment-01 rev 2:** add CODEOWNERS rows that assign boundary files to `@ORG/tech-lead`: `/mobile/packages/fd_application/lib/src/**/ports/`, `/mobile/tool/check_layers.dart`, `/backend/src/fasol_api/**/application/ports.py`, `/backend/src/fasol_api/shared/messaging/` and `/backend/pyproject.toml` (which holds the import-linter contracts).

This task needs A15 done: a GitHub **Team** org exists and the team members have seats. Under the vault rules, the **owner runs the push**. Claude may prepare the commands but does not push.

**Files:**
- Create: `.github/CODEOWNERS`
- Configure: org teams, the repository, merge settings and the `main` ruleset (remote state, no files)

**Interfaces:**
- Consumes: the `ci-ok` and `two-approvals` checks from Task 11.
- Produces the remote `origin` = `$ORG/foshol-doctor`, with enforced review rules on `main`.

- [ ] **Step 1: Name the org once for this shell**

Run: `export ORG=<org name chosen in A15> && gh api "orgs/$ORG" --jq .plan.name`
Expected: `team`. If you see `free`, stop here: branch protection on private repos needs the Team plan (plan D6).

- [ ] **Step 2: Create the teams**

```bash
for t in tech-lead mobile backend ml agronomy content design; do
  gh api "orgs/$ORG/teams" -f name="$t" -f privacy=closed --jq .slug
done
```

Add people with `gh api -X PUT "orgs/$ORG/teams/<team>/memberships/<github-login>"`. The agronomist goes in `agronomy` and the designer in `design`.

- [ ] **Step 3: Write `.github/CODEOWNERS` and substitute the org**

```
# Last matching pattern wins: general owners first, specific owners after.
*                                              @ORG/tech-lead
/mobile/                                       @ORG/mobile
/backend/                                      @ORG/backend
/ml/                                           @ORG/ml
/contracts/                                    @ORG/tech-lead @ORG/backend @ORG/mobile
/content/packs/**/problems/                    @ORG/agronomy @ORG/content
/content/packs/**/treatments/                  @ORG/agronomy @ORG/content
/content/packs/**/rules/                       @ORG/agronomy @ORG/ml
/content/packs/**/strings/                     @ORG/content @ORG/design
/mobile/packages/fd_domain/lib/src/decision/   @ORG/ml @ORG/mobile
/mobile/packages/fd_domain/lib/src/dosage/     @ORG/agronomy @ORG/mobile
/.github/                                      @ORG/tech-lead
/infra/                                        @ORG/tech-lead
```

Run: `sed -i '' "s#@ORG/#@$ORG/#g" .github/CODEOWNERS && grep -c "@$ORG/" .github/CODEOWNERS`
Expected: `13`.

Then commit: `git add .github/CODEOWNERS && git commit -m "chore(infra): CODEOWNERS for contracts, agronomy and domain rules"`.

- [ ] **Step 4: Create the repository and push `main` (owner)**

```bash
gh repo create "$ORG/foshol-doctor" --private --source . --remote origin --push
gh repo edit "$ORG/foshol-doctor" --enable-squash-merge --enable-merge-commit=false \
  --enable-rebase-merge=false --delete-branch-on-merge
gh api -X PUT "repos/$ORG/foshol-doctor/vulnerability-alerts"
```

Expected: the repo exists with `main` pushed, squash is the only merge method, and Dependabot alerts are on.

- [ ] **Step 5: Create the `main` ruleset**

```bash
gh api "repos/$ORG/foshol-doctor/rulesets" --method POST --input - <<'EOF'
{
  "name": "main-protection",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "rules": [
    { "type": "deletion" },
    { "type": "non_fast_forward" },
    { "type": "required_linear_history" },
    {
      "type": "pull_request",
      "parameters": {
        "required_approving_review_count": 1,
        "dismiss_stale_reviews_on_push": true,
        "require_code_owner_review": true,
        "require_last_push_approval": true,
        "required_review_thread_resolution": true
      }
    },
    {
      "type": "required_status_checks",
      "parameters": {
        "strict_required_status_checks_policy": false,
        "required_status_checks": [ { "context": "ci-ok" }, { "context": "two-approvals" } ]
      }
    }
  ]
}
EOF
```

Expected: the command returns JSON with `"enforcement": "active"`. After this, `git push origin main` is rejected for everyone.

- [ ] **Step 6: Prove the gates on a throwaway PR, then close it**

```bash
git switch -c chore/FD-0-ci-smoke
printf '\n' >> contracts/README.md
git commit -am "chore(contracts): CI smoke test (do not merge)"
git push -u origin HEAD
gh pr create --draft --title "chore(contracts): CI smoke test" --body "Verifies ci-ok and two-approvals. Close without merging."
gh pr checks --watch
```

Expected:
- `ci-ok` passes. The `mobile` and `backend` jobs ran, because `contracts/**` matches both filters.
- `two-approvals` **fails** with `distinct current approvals: 0`.

Clean up:
```bash
PR=$(gh pr view --json number --jq .number)
git switch main
gh pr close "$PR" --delete-branch
```

If any check never appears, fix the check name in the ruleset: it must match the job names exactly (`ci-ok`, `two-approvals`).

---

### Task 14: Week-2 spikes S1–S6 on the day-1 phones (go/no-go for Flutter)

> **Amendment-02:** S1, S2 and S5 may be developed and functionally smoke-tested on an Android Studio emulator before the day-1 phones arrive. Every **Pass:** threshold below is still measured on real phones only — the emulator only unblocks writing and debugging the spike code early. S3, S4 and S6 have no emulator option (see amendment-02 §2 for why). `spikes/RESULTS.md` gets a **Rig** column so an emulator functional-check is never read as a pass/fail measurement.

Spike code is **throwaway** (plan §11):
- It lives in `spikes/fd_spikes/` on a branch named `spike/phase-0` and is never merged.
- It stays outside the pub workspace and every CI filter.
- It copies `frame_quality.dart` rather than depending on workspace packages, because a package declared `resolution: workspace` can't be path-depended on from outside the workspace.

Only `spikes/RESULTS.md` and the ADR-0002 update are merged, through a normal PR.

"Cheapest phone" means the 2 GB / Android Go device. Run every measurement in `--profile` or `--release` mode, never debug.

**Files:**
- Branch `spike/phase-0` only: `spikes/fd_spikes/` (via `flutter create`) and `spikes/lowend-arm64.json`
- Merged: `spikes/RESULTS.md`, and `decisions/0002-flutter-with-native-escape-hatch.md` (the results section)

**Interfaces:**
- Produces: a decision per spike, `keep Flutter` or `native plugin for X`. `phase-1-plan.md` reads these decisions.

- [ ] **Step 1: Create the spike app and tooling**

```bash
git switch -c spike/phase-0
mkdir -p spikes && cd spikes
fvm flutter create --org dev.fasoldoctor.spikes --project-name fd_spikes --platforms android fd_spikes
cp ../mobile/packages/fd_inference/lib/src/quality/frame_quality.dart fd_spikes/lib/
brew install bundletool ffmpeg
```

`spikes/lowend-arm64.json`:

```json
{ "supportedAbis": ["arm64-v8a"], "supportedLocales": ["bn"], "screenDensity": 320, "sdkVersion": 30 }
```

`spikes/RESULTS.md`:

```markdown
# Phase 0 spike results

Phones: <model / Android version / RAM> ×3 (from plan §8.4)

| Spike | Rig | Phone | Measured | Criterion (plan §11) | Pass? | Notes |
|---|---|---|---|---|---|---|
```

**Rig** is `emulator` or the phone model. Only real-phone rows carry a Pass/Fail verdict (amendment-02); emulator rows for S1/S2/S5 are functional smoke-checks and leave Pass? blank.

- [ ] **Step 2: Dependency review (plan §11)**

For each candidate, record in `RESULTS.md` its latest version, when it was last published, whether it supports Flutter 3.41.7, and its open critical issues:
`flutter_riverpod`, `go_router`, `drift`, `workmanager` (≥ 0.9.0+3), `camera`, `just_audio`, `record`, `flutter_local_notifications`, `permission_handler`, `firebase_messaging`, `share_plus`, `app_links`, `flutter_image_compress`, `uuid`, `sentry_flutter`, an ed25519 library.

Use the Vercel Labs browser agent or the pub.dev API for this; per the vault rules, never Claude in Chrome.

Settle the three questions the reviewers raised:
- `tflite_flutter` vs `flutter_litert` vs a thin Kotlin LiteRT plugin;
- whether drift now bundles SQLite, which would make `sqlite3_flutter_libs` unnecessary;
- whether a maintained Dart tus client exists; otherwise write about 150 lines in `fd_data` in Phase 1.

Then add the chosen packages with `fvm flutter pub add ...` inside `spikes/fd_spikes`.

- [ ] **Step 3: S1 — live capture coaching**

Wire the camera stream to the copied `FrameQuality`, using YUV420 at `ResolutionPreset.medium`:

```dart
await controller.startImageStream((CameraImage image) {
  final y = image.planes.first;
  final plane = LumaPlane(
    bytes: y.bytes,
    width: image.width,
    height: image.height,
    rowStride: y.bytesPerRow,
  );
  final watch = Stopwatch()..start();
  final quality = FrameQuality.measure(plane, step: 4);
  analysisMicros.add(watch.elapsedMicroseconds);
  latest.value = quality;
});
```

Measure:
- analysed frames per second;
- p95 analysis time;
- UI frame rate, from `flutter run --profile` with the performance overlay, or DevTools;
- peak PSS over 10 minutes, from `adb shell dumpsys meminfo dev.fasoldoctor.spikes.fd_spikes | grep TOTAL`, sampled every 30 s.

Also note any rendering artefacts on Unisoc/PowerVR GPUs.

**Pass:** ≥ 5 analysed frames/s, UI ≥ 50 fps, peak PSS ≤ 350 MB, and stable for 10 minutes.

- [ ] **Step 4: S2 — LiteRT inference**

Use the stand-in model: a MobileNetV3-class int8 `.tflite` from the ML engineer, or the Teachable Machine export (plan §7 step 1).

For 20 photos taken on the phone:
1. Decode and resize to the model input size **natively** with `flutter_image_compress`.
2. Run the interpreter on a background isolate, with the default CPU/XNNPACK delegate and no NNAPI.
3. Record cold latency (the first run after app start) and warm latency (the median of the other 19), measured from JPEG to scores.

**Pass:** < 2 s cold, < 800 ms warm.

- [ ] **Step 5: S3 — size and 16 KB alignment**

Include every package chosen in Step 2, 12 short Opus files, and the stand-in model:

```bash
ffmpeg -f lavfi -i sine=frequency=440:duration=2 -c:a libopus -b:a 16k fd_spikes/assets/sample.opus
cd fd_spikes && fvm flutter build appbundle --release
bundletool build-apks --bundle=build/app/outputs/bundle/release/app-release.aab --output=/tmp/fd.apks
bundletool get-size total --apks=/tmp/fd.apks --device-spec=../lowend-arm64.json
bundletool build-apks --bundle=build/app/outputs/bundle/release/app-release.aab --output=/tmp/fd-universal.apks --mode=universal
unzip -o /tmp/fd-universal.apks universal.apk -d /tmp && unzip -o /tmp/universal.apk 'lib/arm64-v8a/*.so' -d /tmp/fd-so
"$ANDROID_HOME/build-tools/36.1.0/zipalign" -c -P 16 -v 4 /tmp/universal.apk | tail -1
for so in /tmp/fd-so/lib/arm64-v8a/*.so; do
  printf '%s ' "$(basename "$so")"
  "$ANDROID_HOME"/ndk/*/toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-objdump -p "$so" | grep -m1 -o 'align 2\*\*[0-9]*'
done
```

After installing on the cheapest phone and opening the app once, record `adb shell dumpsys diskstats`: the app size plus the data size for the package.

**Pass:**
- bundletool download ≤ 40 MB (arm64 low-end spec);
- on disk after first run ≤ 60 MB;
- `zipalign` ends with `Verification successful`;
- every `.so` shows `align 2**14` or higher.

- [ ] **Step 6: S4 — background sync on the battery-killer OEM**

Start the backend where the phones can reach it: `cd backend && FASOL_ENV=local uv run uvicorn fasol_api.main:app --host 0.0.0.0 --port 8000`.

The spike writes 50 events into a drift outbox (WAL + `busy_timeout`) and drains it from a workmanager task. The task has a network constraint and pushes with `http` to `http://<mac-lan-ip>:8000/v1/sync/push` using the dev headers.

```dart
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async => drainOutbox());
}

// in main():
await Workmanager().initialize(callbackDispatcher);
await Workmanager().registerPeriodicTask(
  'outbox',
  'drain-outbox',
  frequency: const Duration(minutes: 15),
  constraints: Constraints(networkType: NetworkType.connected),
);
```

```dart
// drift connection used by both the UI isolate and the background engine
NativeDatabase.createInBackground(
  file,
  setup: (db) {
    db.execute('PRAGMA journal_mode=WAL');
    db.execute('PRAGMA busy_timeout=5000');
  },
);
```

Run **20 trials per phone**, with 5 in each scenario. Each trial starts with a full outbox and the network off.

| Scenario | What to do |
|---|---|
| (a) swipe-away | Swipe the app away, then turn the network on. |
| (b) reboot | Reboot and don't open the app, then turn the network on. |
| (c) overnight Doze | Leave the screen off for 12 h in Doze, then turn the network on. |
| (d) battery saver | Turn battery saver on, then turn the network on. |

After each trial:
- record the time until the backend has all 50 events;
- check for lock errors with `adb logcat -d | grep -ci "database is locked"`.

**Pass:** on every phone, ≥ 19 of 20 trials drain within 30 minutes, with zero `database is locked`.

- [ ] **Step 7: S5 — Bangla rendering and audio start**

Render `ব্যাকটেরিয়াল লিফ ব্লাইট` and `ইউরিয়া বাড়াবেন না` on each phone. Screenshot it with the system font and with a bundled Noto Sans Bengali, and check the conjuncts against a Bangla reader's judgement.

Play `assets/sample.opus` with `just_audio` on route entry. Log the time from `Navigator.push` to the first `playing == true` on `playerStateStream`, taking the median of 20.

**Pass:** conjuncts are correct (with the bundled font if the system font fails), and audio starts in < 300 ms.

- [ ] **Step 8: S6 — follow-up reminders survive the real world**

Schedule the reminder with `flutter_local_notifications` `zonedSchedule(...)`, using `androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle`. Don't request the exact-alarm permission. The spike also keeps a local `follow_ups` table and re-schedules from it every time the app opens, and a "Due follow-ups" screen reads that table (the Home fallback card).

On each phone, schedule a reminder 3 days out, then run each check:
1. Reboot.
2. Swipe-kill the app the way the OEM allows.
3. Move the clock forward 3 days in Settings. Expect the notification within 15 minutes.
4. Repeat with notification permission denied, and confirm the follow-up shows on the "Due follow-ups" screen.
5. Keep one real-time reminder at +3 days on every phone, checked on day 3–4 (this runs into week 3).

**Pass:** it fires on 3/3 phones for each of checks 1–3, and the fallback works in check 4.

- [ ] **Step 9: Decide, record, merge the results only**

Fill in `spikes/RESULTS.md` and the ADR-0002 results table. The go/no-go review happens at the end of week 2, with the tech lead, both mobile engineers and the product lead. Each failed spike becomes a Phase 1 task, named in the ADR, for the native fallback listed in plan §11.

```bash
git switch main && git switch -c docs/FD-0-spike-results
git checkout spike/phase-0 -- spikes/RESULTS.md
git add spikes/RESULTS.md decisions/0002-flutter-with-native-escape-hatch.md
git commit -m "docs(infra): Phase 0 spike results and Flutter go/no-go decision"
git push -u origin HEAD && gh pr create --title "docs(infra): Phase 0 spike results and Flutter go/no-go decision" --body "Results for S1–S6; decisions recorded in ADR-0002."
```

---

## Phase 0 exit checklist

- [ ] Tasks 1–13 are merged, and `ci-ok` is green on `main`.
- [ ] `make doctor` shows `ok` on every engineer's machine.
- [ ] The Task 10 exit test passes against the local backend on at least two machines.
- [ ] The contract gate is proven: CODEOWNERS plus the `two-approvals` check blocked the Task 13 smoke PR.
- [ ] S1–S6 are recorded in `spikes/RESULTS.md` and ADR-0002, with one decision per spike.
- [ ] Plan §10 items A0–A17 have been reviewed at the Monday meeting: owners confirmed, and blockers escalated. **A2 photo collection is running.**
- [ ] The A11 applicationId decision is dated before week 6.
- [ ] `phase-1-plan.md` is written from the spike outcomes. Its first tasks are the drift outbox + dead-letter, and device enrolment.
- [ ] `Project_Status.md` (`current_phase: phase-1-offline-slice`) and `log.md` are updated.

---

## Self-review record

**Spec coverage** (master plan §12 Phase 0, mapped to tasks):

| Plan §12 Phase 0 item | Task |
|---|---|
| Repo, org, rulesets, CODEOWNERS | T1, T13 |
| Monorepo skeleton | T1, T2, T6 |
| fvm and `make doctor` | T1 |
| Docker stack | T3 (Postgres + Redis) |
| `ci.yml` green on skeletons | T11 |
| Sentry | T2 (backend, DSN-gated) |
| ADRs 0001–0009 | T12 |
| Contracts frozen with shared fixtures | T4, plus the content-pack schema in T9 |
| `PlaceholderModel` | T8 |
| Content-pack schema + tooling | T9 |
| Spikes S1–S6 | T14 |
| Exit criterion | T10 |

**Deliberate deviations from the master plan** (none change a decision):
1. S3-compatible storage and tusd move to Phase 1, once an arm64-capable image is verified (§8.3).
2. `build_pack.py` build, signing and deltas move to Phase 1; Phase 0 ships `validate` only.
3. Flutter Sentry arrives with the real app in Phase 1; backend Sentry is in T2.
4. `DecisionPolicy` is pulled forward from Phase 1 into Phase 0 (T7), because the exit test must go through the contract result rather than raw scores.
5. The OpenAPI contract is `contracts/openapi.json` (generated), not a hand-written `openapi.yaml`.
6. The CI emulator nightly, release (AAB / bundletool / 16 KB / signing) and content-preview jobs arrive with the app in Phase 1.

**Placeholder scan:** each code step contains complete code. The deliberate fill-ins are the org name (`$ORG`, set in Task 13 Step 1) and the spike measurements (Task 14).

**Name consistency:** these names are used consistently across Tasks 5–10:
- `canonicalJson`
- `canonicalSha256`
- `CaseEvent.create` / `.fromJson` / `.toEnvelopeJson`
- `EventOrderKey`
- `orderForProjection`
- `ModelScores.fromJson(json, modelVersion:)`
- `ScoredEvidence`
- `Calibration.fromJson`
- `DecisionPolicy.decide`
- `InferenceResult.toJson` / `.top` / `.abstain`
- `PlaceholderModel.fromJson`
- `ModelInput`
- `SyncPushClient.push`
- `ingest`
- `org_session`
- `device_context`
- `get_session_factory`
