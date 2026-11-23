"""
Acceptance-style tests for SAP column naming (check_sap_column_naming.py).

| Criterion | How it is tested |
|-----------|------------------|
| PR renames non-flexible glossary column → failures.csv, exit 1 | `test_pr_rename_non_flexible_fails_with_failures_csv` |
| Approved flexible alias → pass + review.csv | `test_flexible_approved_alias_passes_and_in_review_csv` |
| Net-new column → pass + review reason | `test_net_new_column_review_not_in_glossary_rename` |
| Removed column → removed.csv | `test_removed_column_in_removed_csv` |
| TRY_CAST ``AS INTEGER`` not a false removed column | `test_try_cast_type_not_in_removed_when_base_matches_head`, `test_try_cast_with_dbt_source_jinja_not_in_removed` |
| ``CAST(... AS NUMBER(...))`` + if/else ``source`` (KONP-style) | `test_cast_as_number_not_false_removed_when_if_else_source` |
| Exception → omit from all CSV outputs | `test_exception_suppresses_all_outputs_for_that_column` |
| Orphan exception (waived column gone from SQL) | `exception_warnings.csv` + stderr (`test_orphan_exception_warning_when_column_not_in_compiled_output`) |
| Sticky PR comment updates on push | Workflow lists `marocchino/sticky-pull-request-comment` + `pr_comment.md` (`test_workflow_has_sticky_pr_comment_action`); full refresh is Actions behavior |
| Glossary-only path trigger | `docs/glossaries/sap/**` in workflow (`test_workflow_triggers_on_glossary_path_not_only_sap_yml`) |
| Glossary/exceptions in `CHANGED_FILES` → full fleet | `test_ci_glossary_path_in_changed_files_full_fleet_catches_second_model`, `test_ci_exceptions_path_in_changed_files_full_fleet_catches_second_model` |
| SQL-only `CHANGED_FILES` → diff-scoped paths | `test_ci_sql_only_diff_scoped_does_not_check_second_model` |
| Runnable locally | `test_cli_local_invocation_exits_cleanly`, `test_help_runs` |
| ``CASE`` / multi-col → ``sap_source_field`` hints | `test_classify_case_single_column_sets_sap_source_field`, `test_classify_case_multi_column_joins_sap_source_fields` |

Tests set ``SAP_COLUMN_NAMING_REPO_ROOT`` to a temp repo (see ``check_sap_column_naming.py``).

Run (from repo root, after ``pip install -r requirements.txt``)::

    python3 -m pytest tests/test_sap_column_naming.py -q
"""
from __future__ import annotations

import csv
import os
import subprocess
import sys
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[1]
SCRIPT = REPO_ROOT / ".github" / "workflows" / "scripts" / "check_sap_column_naming.py"
WORKFLOW_YML = REPO_ROOT / ".github" / "workflows" / "sap-column-naming.yml"
MODEL_REL = "models/edw/staging/sap/stg_sap__fixture.sql"
COMPILED_REL = "target/compiled/jcrew/models/edw/staging/sap/stg_sap__fixture.sql"
MODEL2_REL = "models/edw/staging/sap/stg_sap__fixture2.sql"
COMPILED2_REL = "target/compiled/jcrew/models/edw/staging/sap/stg_sap__fixture2.sql"
GLOSSARY_COLUMNS_REL = "docs/glossaries/sap/columns.yml"
EXCEPTIONS_REL = "docs/exceptions/sap.yml"


def _run_git(tmp: Path, *args: str) -> None:
    subprocess.run(["git", *args], cwd=tmp, check=True, capture_output=True, text=True)


def _init_git(tmp: Path) -> None:
    # Empty template avoids copying sample hooks; some sandboxes still block `.git/hooks` under /tmp.
    tpl = tmp / ".pytest_git_template"
    (tpl / "hooks").mkdir(parents=True, exist_ok=True)
    r = subprocess.run(
        ["git", "-c", "init.defaultBranch=main", "init", f"--template={tpl}"],
        cwd=tmp,
        capture_output=True,
        text=True,
    )
    if r.returncode != 0 and ".git/hooks" in (r.stderr or "") and "not permitted" in (r.stderr or "").lower():
        pytest.skip("git cannot create .git/hooks here (restricted environment); run pytest from a normal checkout")
    r.check_returncode()
    _run_git(tmp, "config", "user.email", "pytest@example.com")
    _run_git(tmp, "config", "user.name", "pytest")


def _set_origin_main(tmp: Path) -> None:
    r = subprocess.run(
        ["git", "rev-parse", "main"],
        cwd=tmp,
        capture_output=True,
        text=True,
        check=True,
    )
    sha = r.stdout.strip()
    subprocess.run(
        ["git", "update-ref", "refs/remotes/origin/main", sha],
        cwd=tmp,
        check=True,
        capture_output=True,
    )


def _write_tree(
    tmp: Path,
    *,
    glossary: str,
    exceptions: str,
    model_sql: str,
    compiled_sql: str,
    model2_sql: str | None = None,
    compiled2_sql: str | None = None,
) -> None:
    (tmp / "dbt_project.yml").write_text("name: 'jcrew'\n", encoding="utf-8")
    gdir = tmp / "docs" / "glossaries" / "sap"
    gdir.mkdir(parents=True, exist_ok=True)
    (gdir / "columns.yml").write_text(glossary, encoding="utf-8")
    ed = tmp / "docs" / "exceptions"
    ed.mkdir(parents=True, exist_ok=True)
    (ed / "sap.yml").write_text(exceptions, encoding="utf-8")
    mpath = tmp / MODEL_REL
    mpath.parent.mkdir(parents=True, exist_ok=True)
    mpath.write_text(model_sql, encoding="utf-8")
    cpath = tmp / COMPILED_REL
    cpath.parent.mkdir(parents=True, exist_ok=True)
    cpath.write_text(compiled_sql, encoding="utf-8")
    if model2_sql is not None and compiled2_sql is not None:
        m2 = tmp / MODEL2_REL
        m2.parent.mkdir(parents=True, exist_ok=True)
        m2.write_text(model2_sql, encoding="utf-8")
        c2 = tmp / COMPILED2_REL
        c2.parent.mkdir(parents=True, exist_ok=True)
        c2.write_text(compiled2_sql, encoding="utf-8")


def _commit_all(tmp: Path, message: str) -> None:
    _run_git(tmp, "add", "-A")
    _run_git(tmp, "commit", "-m", message, "--allow-empty")


def _fixture_pr_repo(
    tmp: Path,
    *,
    base_model: str,
    head_model: str,
    base_compiled: str,
    head_compiled: str,
    glossary: str,
    exceptions: str,
    base_model2: str | None = None,
    head_model2: str | None = None,
    base_compiled2: str | None = None,
    head_compiled2: str | None = None,
) -> Path:
    """main = base, branch pr = head; origin/main tracks main."""
    _init_git(tmp)
    _write_tree(
        tmp,
        glossary=glossary,
        exceptions=exceptions,
        model_sql=base_model,
        compiled_sql=base_compiled,
        model2_sql=base_model2,
        compiled2_sql=base_compiled2,
    )
    _commit_all(tmp, "base")
    _run_git(tmp, "branch", "-M", "main")
    _run_git(tmp, "checkout", "-b", "pr")
    _write_tree(
        tmp,
        glossary=glossary,
        exceptions=exceptions,
        model_sql=head_model,
        compiled_sql=head_compiled,
        model2_sql=head_model2,
        compiled2_sql=head_compiled2,
    )
    _commit_all(tmp, "head")
    _set_origin_main(tmp)
    return tmp


def _run_naming(
    tmp: Path,
    out: Path,
    *,
    ci: bool,
    changed_files: str = "",
) -> int:
    out.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env["SAP_COLUMN_NAMING_REPO_ROOT"] = str(tmp)
    env["SAP_COLUMN_NAMING_OUT"] = str(out)
    env["SAP_COLUMN_NAMING_BASE_REF"] = "origin/main"
    if changed_files:
        env["CHANGED_FILES"] = changed_files
    r = subprocess.run(
        [
            sys.executable,
            str(SCRIPT),
            *(["--ci"] if ci else []),
            "--base-ref",
            "origin/main",
            MODEL_REL,
        ],
        cwd=tmp,
        env=env,
        capture_output=True,
        text=True,
    )
    return r.returncode


def _read_csv_rows(path: Path) -> list[list[str]]:
    if not path.is_file():
        return []
    with path.open(encoding="utf-8", newline="") as f:
        rows = list(csv.reader(f))
    return rows[1:] if len(rows) > 1 else []


GLOSSARY_MINIMAL = """schema_version: 2
columns:
  accounting_document_id:
    source_fields:
    - BELNR
    flexible: false
    description: Test BELNR
  amount:
    source_fields:
    - DMBTR
    flexible: true
    description: Amount
    aliases:
    - amount_local_currency
"""

EXCEPTIONS_EMPTY = """schema_version: 1
exceptions: []
"""

EXCEPTIONS_ORPHAN_STALE = """schema_version: 1
exceptions:
  - model: stg_sap__fixture
    column: stale_waiver_col
    reason: test orphan
    approved_by: pytest
    approved_date: "2026-01-01"
"""

SQL_BASE_OK = """WITH
source AS (SELECT 1 AS belnr),
renamed AS (
        SELECT
                belnr AS accounting_document_id
        FROM source
)
SELECT * FROM renamed
"""

SQL_HEAD_BAD_RENAME = """WITH
source AS (SELECT 1 AS belnr),
renamed AS (
        SELECT
                belnr AS bad_accounting_id
        FROM source
)
SELECT * FROM renamed
"""

SQL_HEAD_FLEX_ALIAS = """WITH
source AS (SELECT 1 AS dmbtr),
renamed AS (
        SELECT
                dmbtr AS amount_local_currency
        FROM source
)
SELECT * FROM renamed
"""

SQL_BASE_TWO_COLS = """WITH
source AS (SELECT 1 AS a, 2 AS b),
renamed AS (
        SELECT
                a AS keep_me,
                b AS drop_me
        FROM source
)
SELECT * FROM renamed
"""

SQL_HEAD_ONE_COL = """WITH
source AS (SELECT 1 AS a),
renamed AS (
        SELECT
                a AS keep_me
        FROM source
)
SELECT * FROM renamed
"""

SQL_HEAD_NETNEW = """WITH
source AS (SELECT 1 AS zzz_unused),
renamed AS (
        SELECT
                zzz_unused AS brand_new_col
        FROM source
)
SELECT * FROM renamed
"""

# TRY_CAST(... AS INTEGER): regex-only base extraction used to treat INTEGER as a removed alias.
SQL_TRY_CAST_STABLE = """WITH source AS (
    SELECT 1 AS mjahr
),
renamed_columns AS (
    SELECT
        TRY_CAST(mjahr AS INTEGER) AS material_document_year
    FROM source
)
SELECT * FROM renamed_columns
"""

SQL_DBT_FROM_TRY_CAST = """WITH source AS (
    SELECT * FROM {{ source('sap', 'mkpf_v') }}
),
renamed_columns AS (
    SELECT
        TRY_CAST(mjahr AS INTEGER) AS material_document_year
    FROM source
)
SELECT * FROM renamed_columns
"""

SQL_COMPILED_FROM_TRY_CAST = """WITH source AS (
    SELECT * FROM (SELECT 1 AS mjahr) AS _dbt_src
),
renamed_columns AS (
    SELECT
        TRY_CAST(mjahr AS INTEGER) AS material_document_year
    FROM source
)
SELECT * FROM renamed_columns
"""


def test_pr_rename_non_flexible_fails_with_failures_csv(tmp_path: Path) -> None:
    """Rename BELNR output away from glossary key → hard failure + failures.csv row."""
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_OK,
        head_model=SQL_HEAD_BAD_RENAME,
        base_compiled=SQL_BASE_OK,
        head_compiled=SQL_HEAD_BAD_RENAME,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 1
    fails = _read_csv_rows(out / "failures.csv")
    assert len(fails) >= 1
    row = fails[0]
    assert row[0] == "stg_sap__fixture"
    assert "BELNR" in row[2].upper() or row[2] == "BELNR"
    assert row[3] == "accounting_document_id"
    assert row[4] == "bad_accounting_id"


def test_flexible_approved_alias_passes_and_in_review_csv(tmp_path: Path) -> None:
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_OK,
        head_model=SQL_HEAD_FLEX_ALIAS,
        base_compiled=SQL_BASE_OK,
        head_compiled=SQL_HEAD_FLEX_ALIAS,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0
    reviews = _read_csv_rows(out / "review.csv")
    reasons = [r[-1] for r in reviews]
    assert "flexible_alias" in reasons
    assert any("amount_local_currency" in r for r in reviews)


def test_net_new_column_review_not_in_glossary_rename(tmp_path: Path) -> None:
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_OK,
        head_model=SQL_HEAD_NETNEW,
        base_compiled=SQL_BASE_OK,
        head_compiled=SQL_HEAD_NETNEW,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0
    reviews = _read_csv_rows(out / "review.csv")
    assert any(r[-1] == "not_in_glossary_rename" and "brand_new_col" in r for r in reviews)


def test_removed_column_in_removed_csv(tmp_path: Path) -> None:
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_TWO_COLS,
        head_model=SQL_HEAD_ONE_COL,
        base_compiled=SQL_BASE_TWO_COLS,
        head_compiled=SQL_HEAD_ONE_COL,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0
    removed = _read_csv_rows(out / "removed.csv")
    cols = [r[2] for r in removed if len(r) > 2]
    assert "drop_me" in cols


def test_try_cast_type_not_in_removed_when_base_matches_head(tmp_path: Path) -> None:
    """sqlglot base extraction must not treat INTEGER inside TRY_CAST(... AS INTEGER) as a column."""
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_TRY_CAST_STABLE,
        head_model=SQL_TRY_CAST_STABLE,
        base_compiled=SQL_TRY_CAST_STABLE,
        head_compiled=SQL_TRY_CAST_STABLE,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0
    removed = _read_csv_rows(out / "removed.csv")
    cols = [r[2] for r in removed if len(r) > 2]
    assert "INTEGER" not in cols
    assert cols == []


def test_try_cast_with_dbt_source_jinja_not_in_removed(tmp_path: Path) -> None:
    """FROM {{ source(...) }} stripped to a dummy subquery; base aliases match compiled head."""
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_DBT_FROM_TRY_CAST,
        head_model=SQL_DBT_FROM_TRY_CAST,
        base_compiled=SQL_COMPILED_FROM_TRY_CAST,
        head_compiled=SQL_COMPILED_FROM_TRY_CAST,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0
    removed = _read_csv_rows(out / "removed.csv")
    cols = [r[2] for r in removed if len(r) > 2]
    assert "INTEGER" not in cols


SQL_KONP_LIKE = """WITH
source AS (
    SELECT * FROM
    {% if var("is_sap_qax") == "true" %}
        {{ source('sap_qx', 'konp_v') }}
    {% else %}
        {{ source('sap', 'konp_v') }}
    {% endif %}
),
renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['MANDT','KNUMH','KOPOS']) }} AS pk,
        MANDT AS client_id,
        CAST(KBETR AS NUMBER(38,2)) AS rate
    FROM source
)
SELECT * FROM renamed
"""

SQL_KONP_LIKE_COMPILED = """WITH
source AS (
    SELECT * FROM (SELECT 1 AS mandt, 2 AS knumh, 3 AS kopos, 4 AS kbetr) AS _dbt_src
),
renamed AS (
    SELECT
        1 AS pk,
        mandt AS client_id,
        CAST(kbetr AS NUMBER(38,2)) AS rate
    FROM source
)
SELECT * FROM renamed
"""


def test_cast_as_number_not_false_removed_when_if_else_source(tmp_path: Path) -> None:
    """{% if %}/{% else %}/{% endif %} around two sources must not break parse nor regex (KONP-style)."""
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_KONP_LIKE,
        head_model=SQL_KONP_LIKE,
        base_compiled=SQL_KONP_LIKE_COMPILED,
        head_compiled=SQL_KONP_LIKE_COMPILED,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0
    removed = _read_csv_rows(out / "removed.csv")
    cols = [r[2] for r in removed if len(r) > 2]
    assert "number" not in cols
    assert cols == []


def test_orphan_exception_warning_when_column_not_in_compiled_output(tmp_path: Path) -> None:
    """Exception row for (model, column) where column is not in compiled output → exception_warnings.csv."""
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_OK,
        head_model=SQL_BASE_OK,
        base_compiled=SQL_BASE_OK,
        head_compiled=SQL_BASE_OK,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_ORPHAN_STALE,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0
    warns = _read_csv_rows(out / "exception_warnings.csv")
    assert any(len(r) >= 2 and r[0] == "stg_sap__fixture" and r[1] == "stale_waiver_col" for r in warns)
    assert any("remove stale exception" in " ".join(r).lower() for r in warns)


def test_exception_suppresses_all_outputs_for_that_column(tmp_path: Path) -> None:
    out = tmp_path / "out"
    exceptions = """schema_version: 1
exceptions:
  - model: stg_sap__fixture
    column: bad_accounting_id
    reason: test
    approved_by: pytest
    approved_date: 2026-01-01
"""
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_OK,
        head_model=SQL_HEAD_BAD_RENAME,
        base_compiled=SQL_BASE_OK,
        head_compiled=SQL_HEAD_BAD_RENAME,
        glossary=GLOSSARY_MINIMAL,
        exceptions=exceptions,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0
    fails = _read_csv_rows(out / "failures.csv")
    reviews = _read_csv_rows(out / "review.csv")
    removed = _read_csv_rows(out / "removed.csv")
    blob = str(fails) + str(reviews) + str(removed)
    assert "bad_accounting_id" not in blob


def test_workflow_triggers_on_glossary_path_not_only_sap_yml() -> None:
    """Ticket: glossary edits trigger CI; repo uses docs/glossaries/sap/** not a single sap.yml."""
    text = WORKFLOW_YML.read_text(encoding="utf-8")
    assert "docs/glossaries/sap/**" in text
    assert "docs/exceptions/sap.yml" in text


def test_workflow_has_sticky_pr_comment_action() -> None:
    """Sticky comment step present (actual refresh on push is GitHub Actions behavior)."""
    text = WORKFLOW_YML.read_text(encoding="utf-8")
    assert "marocchino/sticky-pull-request-comment" in text
    assert "pr_comment.md" in text


def test_ci_sql_only_diff_scoped_does_not_check_second_model(tmp_path: Path) -> None:
    """Only the changed staging path is checked; another model can violate the glossary undetected."""
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_OK,
        head_model=SQL_BASE_OK,
        base_compiled=SQL_BASE_OK,
        head_compiled=SQL_BASE_OK,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
        base_model2=SQL_BASE_OK,
        head_model2=SQL_HEAD_BAD_RENAME,
        base_compiled2=SQL_BASE_OK,
        head_compiled2=SQL_HEAD_BAD_RENAME,
    )
    code = _run_naming(repo, out, ci=True, changed_files=MODEL_REL)
    assert code == 0


def test_ci_glossary_path_in_changed_files_full_fleet_catches_second_model(tmp_path: Path) -> None:
    """Glossary (or exceptions) in CHANGED_FILES forces all stg_sap__*.sql — not diff-scoped to one file."""
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_OK,
        head_model=SQL_BASE_OK,
        base_compiled=SQL_BASE_OK,
        head_compiled=SQL_BASE_OK,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
        base_model2=SQL_BASE_OK,
        head_model2=SQL_HEAD_BAD_RENAME,
        base_compiled2=SQL_BASE_OK,
        head_compiled2=SQL_HEAD_BAD_RENAME,
    )
    code = _run_naming(
        repo,
        out,
        ci=True,
        changed_files=f"{GLOSSARY_COLUMNS_REL} {MODEL_REL}",
    )
    assert code == 1
    fails = _read_csv_rows(out / "failures.csv")
    assert any(r[0] == "stg_sap__fixture2" for r in fails)


def test_ci_exceptions_path_in_changed_files_full_fleet_catches_second_model(tmp_path: Path) -> None:
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_BASE_OK,
        head_model=SQL_BASE_OK,
        base_compiled=SQL_BASE_OK,
        head_compiled=SQL_BASE_OK,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
        base_model2=SQL_BASE_OK,
        head_model2=SQL_HEAD_BAD_RENAME,
        base_compiled2=SQL_BASE_OK,
        head_compiled2=SQL_HEAD_BAD_RENAME,
    )
    code = _run_naming(
        repo,
        out,
        ci=True,
        changed_files=f"{EXCEPTIONS_REL} {MODEL_REL}",
    )
    assert code == 1
    fails = _read_csv_rows(out / "failures.csv")
    assert any(r[0] == "stg_sap__fixture2" for r in fails)


@pytest.mark.skipif(not SCRIPT.is_file(), reason="naming script missing")
def test_cli_local_invocation_exits_cleanly(tmp_path: Path) -> None:
    """Script runs locally with SAP_COLUMN_NAMING_REPO_ROOT (same entrypoint as ticket example)."""
    out = tmp_path / "out"
    repo = _fixture_pr_repo(
        tmp_path,
        base_model=SQL_HEAD_FLEX_ALIAS,
        head_model=SQL_HEAD_FLEX_ALIAS,
        base_compiled=SQL_HEAD_FLEX_ALIAS,
        head_compiled=SQL_HEAD_FLEX_ALIAS,
        glossary=GLOSSARY_MINIMAL,
        exceptions=EXCEPTIONS_EMPTY,
    )
    env = os.environ.copy()
    env["SAP_COLUMN_NAMING_REPO_ROOT"] = str(repo)
    env["SAP_COLUMN_NAMING_OUT"] = str(out)
    r = subprocess.run(
        [sys.executable, str(SCRIPT), MODEL_REL],
        cwd=repo,
        env=env,
        capture_output=True,
        text=True,
    )
    assert r.returncode == 0
    assert (out / "failures.csv").is_file()


def test_classify_case_single_column_sets_sap_source_field() -> None:
    """CASE with one underlying column → transformation + that column for review.csv sap_source_field."""
    import importlib.util

    from sqlglot import parse_one

    spec = importlib.util.spec_from_file_location("sap_col", SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    tree = parse_one(
        "SELECT CASE WHEN city2 <> 'x' THEN SUBSTR(city2, 1, 3) ELSE '' END AS district_code FROM s",
        read="snowflake",
    )
    node = tree.expressions[0]
    cls, sf = mod._classify("district_code", node)
    assert cls == "transformation"
    assert sf == "CITY2"


def test_classify_case_multi_column_joins_sap_source_fields() -> None:
    """CASE touching several columns → comma-separated sorted codes."""
    import importlib.util

    from sqlglot import parse_one

    spec = importlib.util.spec_from_file_location("sap_col", SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    tree = parse_one(
        "SELECT CASE WHEN loc = 1 THEN hc ELSE loc END AS region FROM s",
        read="snowflake",
    )
    node = tree.expressions[0]
    cls, sf = mod._classify("region", node)
    assert cls == "transformation"
    assert sf == "HC, LOC"


def test_help_runs() -> None:
    r = subprocess.run(
        [sys.executable, str(SCRIPT), "-h"],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
    )
    assert r.returncode == 0
    assert "SAP" in r.stdout or "column" in r.stdout.lower()
