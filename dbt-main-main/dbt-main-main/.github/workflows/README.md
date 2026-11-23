# GitHub workflows

Short reference for CI/CD in this repo. For step-by-step details, open the YAML files next to this README.

**Python in Actions:** GitHub workflows use **`python-version-file: .github/python-version`** (currently **3.13.5**) for `actions/setup-python`. **Repo root `.python-version`** (e.g. **3.11**) is for **local** pyenv/Homebrew via `Brewfile`—CI and laptop can differ on purpose until you align them.

## `pre-commit-checks.yml`

**When it runs:** on every pull request, and on pushes to `main`.

**What it does (order matters):** checks out the repo, copies the CI dbt profile, installs Python and `requirements.txt`, validates **SAP glossary / exceptions YAML**, caches `dbt_packages`, records changed files, runs **model schema validation**, runs `dbt deps`, then runs **pre-commit** on the changed files only (with `sqlfluff-fix` / `sqlfluff-lint` skipped so the job does not rewrite the PR). **SAP column naming** (compiled SQL + glossary) runs in a separate workflow, `sap-column-naming.yml`.

Uses the `ci_environment` GitHub environment and Snowflake-related vars/secrets for dbt.

### Model schema check (`scripts/check_model_schemas.py`)

**Why:** The default profile uses a placeholder schema (e.g. `UNASSIGNED`). Models must get a real schema from `dbt_project.yml` (`+schema` on the `models.<project_name>` tree), inline `{{ config(schema=...) }}`, or model properties yml (`models[].config.schema` in the same folder). Otherwise they would materialize under `target.schema` only.

**How in CI:** The workflow sets `CHANGED_FILES` to the space-separated list from `trilom/file-changes-action`, then runs:

`python .github/workflows/scripts/check_model_schemas.py --ci`

- **Incremental:** only changed paths under `models/` that are `.sql` files are checked.
- **Full:** if `dbt_project.yml` is among the changed files, **every** `models/**/*.sql` file is checked (so hierarchy refactors cannot miss existing models).

**Debug locally (repo root):**

```bash
# Full project (same as “dbt_project.yml changed”)
CHANGED_FILES='dbt_project.yml' python .github/workflows/scripts/check_model_schemas.py --ci -v

# Specific files (no --ci)
python .github/workflows/scripts/check_model_schemas.py path/to/model.sql
```

`-v` prints `mode` (`full` / `incremental` / `empty`) and how many files will be checked.

If this check fails, open GitHub Actions → `pre-commit-checks` → **Check models have schema configured** to see the exact failing model path and reason. Example: `models/foo/bar.sql — no valid +schema in models.<project> ancestry and no inline config(schema=...)`.

Fixture SQL for manual negative tests lives under `tests/fixtures/check_model_schemas/` (copy into a temporary `models/...` path only for local runs; do not commit unmapped `models/` trees).

### SAP glossary YAML (`scripts/validate_sap_glossary_yaml.py`)

**Why:** Validates the hand-maintained SAP glossary (`docs/glossaries/sap/columns.yml`) and `docs/exceptions/sap.yml`, including **global uniqueness** of each SAP source code across glossary keys (so naming lookup is never “first match wins” by accident).

**Layout:**

| Location | Role |
|----------|------|
| [`docs/README.md`](../../docs/README.md) | SAP glossary + exceptions overview and **CI scope table** (which models / diff vs full column checks). |
| `docs/glossaries/sap/columns.yml` | **Project-level** contract: approved names and SAP field mapping—CI applies this to all SAP staging models (not per-PR overrides). |
| `docs/exceptions/sap.yml` | **Per-model** waivers: explicit `(model, column)` pairs only; does not add columns to the glossary or change project-wide rules. |

**How to: Run/Debug Locally:**
```bash
python .github/workflows/scripts/validate_sap_glossary_yaml.py
dbt compile --select path:models/edw/staging/sap
python .github/workflows/scripts/check_sap_column_naming.py models/edw/staging/sap/stg_sap__vbak.sql
```

**How in CI:** After `pip install`, workflows run `validate_sap_glossary_yaml.py --ci` (same checks as without `--ci`; flag kept for compatibility).

### SAP column naming (`sap-column-naming.yml` + `scripts/check_sap_column_naming.py`)

**Why:** Enforces `docs/glossaries/sap/columns.yml` against **compiled** SAP staging SQL (sqlglot), with PR-scoped diff vs `origin/<base>`, `review.csv` for flexible / net-new columns, `removed.csv` for dropped aliases, and `docs/exceptions/sap.yml` for per-model suppressions.

**How in CI:** On pull requests that touch SAP staging models, the glossary, or exceptions, the workflow runs `dbt compile --select path:models/edw/staging/sap`, then `check_sap_column_naming.py --ci` with `CHANGED_FILES` from `trilom/file-changes-action`. If `CHANGED_FILES` includes any path under `docs/glossaries/sap/` or `docs/exceptions/sap.yml`, **every** `stg_sap__*.sql` model is checked with full-column validation; otherwise only changed staging `.sql` files are checked (diff-scoped columns). See [`docs/README.md`](../../docs/README.md). Artifacts: `failures.csv`, `review.csv`, `removed.csv`, `exception_warnings.csv` (orphan `docs/exceptions/sap.yml` rows vs compiled output — warnings only), `pr_comment.md`. The sticky comment section headers link into **`docs/README.md`** (PR output guide and `reason` codes). Hard failures fail the job after artifacts upload and a sticky PR comment.

**Locally (one model, after compile):**

```bash
dbt compile --select path:models/edw/staging/sap
python .github/workflows/scripts/check_sap_column_naming.py models/edw/staging/sap/stg_sap__vbak.sql
```

**Automated acceptance tests:** `python -m pytest tests/test_sap_column_naming.py -q` (runs in `pre-commit-checks.yml`; use `python3 -m pytest` locally if needed). Uses temporary git repos and `SAP_COLUMN_NAMING_REPO_ROOT` to exercise failures/review/removed/exceptions and to assert `sap-column-naming.yml` path filters and sticky-comment step. Sticky comment **content updates on each workflow run** are enforced by GitHub Actions + `marocchino/sticky-pull-request-comment`, not re-tested in pytest.

## `check-pr-description.yml`

**When it runs:** when a PR is opened, edited, or reopened.

**What it does:** strips HTML comments from the body and requires the remaining description to be longer than 140 characters so the template is actually filled in.

## `deploy.yml`

**When it runs:** on push to `main`.

**What it does:** calls the dbt Cloud API to trigger the configured production job (whole project) for the `main` branch. Requires `DBTCLOUD_API_KEY`.

---

If you add or rename workflows, update this file in the same PR so others can find behavior without diffing YAML.
