#!/usr/bin/env python3
"""
SAP staging column naming vs docs/glossaries/sap/columns.yml (glossary-backed CI).

Uses dbt-compiled SQL under target/compiled/<project>/ (run ``dbt compile --select path:...`` first).
Parses final output columns with sqlglot (Snowflake), classifies rename / cleaning / transformation,
compares to origin/main for new, modified, and removed column aliases. Base-branch output names use the
same sqlglot path on Jinja-stripped ``.sql`` (regex fallback if parse fails); head uses compiled SQL.

Writes failures.csv, review.csv, removed.csv, exception_warnings.csv, and pr_comment.md under
SAP_COLUMN_NAMING_OUT (default .).

``exception_warnings.csv`` lists **orphan exceptions**: ``(model, column)`` rows in ``docs/exceptions/sap.yml``
whose ``column`` does not appear in that model's compiled output (cleanup reminder — does not fail the job).

Exit 1 if failures.csv has any data rows; review-only issues and exception warnings do not fail.

Usage (repo root, after dbt compile)::

    python .github/workflows/scripts/check_sap_column_naming.py \\
        models/edw/staging/sap/stg_sap__vbak.sql

    CHANGED_FILES='models/.../stg_sap__vbak.sql' python ... --ci

When ``CHANGED_FILES`` includes any path under ``docs/glossaries/sap/`` or ``docs/exceptions/sap.yml``,
CI checks **all** ``stg_sap__*.sql`` models with full-column validation (not diff-scoped), even if only
one staging file is listed alongside those rule files.
"""
from __future__ import annotations

import argparse
import csv
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Any, NamedTuple

import yaml

try:
    from sqlglot import exp, parse_one
except ImportError:
    print("error: install sqlglot (see requirements.txt)", file=sys.stderr)
    sys.exit(2)

SAP_SQL_PREFIX = "models/edw/staging/sap/"
# When any of these appear in CHANGED_FILES, validate every SAP staging model and every
# output column (same as glossary-only PRs) — glossary/exception edits have repo-wide blast radius.
SAP_GLOSSARY_SAP_PREFIX = "docs/glossaries/sap/"
SAP_EXCEPTIONS_REL = "docs/exceptions/sap.yml"


def _repo_root() -> Path:
    """Repository root; override with SAP_COLUMN_NAMING_REPO_ROOT for tests."""
    env = os.environ.get("SAP_COLUMN_NAMING_REPO_ROOT", "").strip()
    if env:
        return Path(env).expanduser().resolve()
    return Path(__file__).resolve().parents[3]


def _glossary_path() -> Path:
    return _repo_root() / "docs" / "glossaries" / "sap" / "columns.yml"


def _exceptions_path() -> Path:
    return _repo_root() / "docs" / "exceptions" / "sap.yml"


def _sap_sql_dir() -> Path:
    return _repo_root() / "models" / "edw" / "staging" / "sap"


def _dbt_project_yml() -> Path:
    return _repo_root() / "dbt_project.yml"

_CLEANING_NAMES = frozenset(
    n.upper()
    for n in (
        "NULLIF",
        "COALESCE",
        "CAST",
        "TRY_CAST",
        "TRY_TO_NUMBER",
        "TRIM",
        "LTRIM",
        "RTRIM",
        "UPPER",
        "LOWER",
        "LPAD",
        "RPAD",
        "ROUND",
        "ABS",
        "LENGTH",
        "LEN",
        "CONCAT",
        "SUBSTRING",
        "LEFT",
        "RIGHT",
        "TO_VARCHAR",
        "TO_CHAR",
        "TO_DATE",
        "TO_TIMESTAMP",
    )
)


def _project_name() -> str:
    with _dbt_project_yml().open(encoding="utf-8") as f:
        data = yaml.safe_load(f) or {}
    name = data.get("name")
    if not name or not str(name).strip():
        raise SystemExit("dbt_project.yml: missing top-level name")
    return str(name).strip()


def _load_glossary() -> dict[str, Any]:
    with _glossary_path().open(encoding="utf-8") as f:
        data = yaml.safe_load(f) or {}
    return data.get("columns") or {}


def _read_exception_pairs() -> list[tuple[str, str]]:
    """Ordered (model, column) pairs from docs/exceptions/sap.yml (validated separately)."""
    if not _exceptions_path().is_file():
        return []
    with _exceptions_path().open(encoding="utf-8") as f:
        data = yaml.safe_load(f) or {}
    out: list[tuple[str, str]] = []
    for row in data.get("exceptions") or []:
        if not isinstance(row, dict):
            continue
        m, c = row.get("model"), row.get("column")
        if isinstance(m, str) and isinstance(c, str) and m.strip() and c.strip():
            out.append((m.strip(), c.strip()))
    return out


def _load_exceptions() -> set[tuple[str, str]]:
    return set(_read_exception_pairs())


def _aliases_from_compiled(project: str, model: str) -> tuple[set[str] | None, str]:
    """Final output column names from compiled SQL, or (None, error_tag)."""
    rel = f"{SAP_SQL_PREFIX}{model}.sql"
    compiled = _compiled_sql_path(project, rel)
    if not compiled.is_file():
        return None, "compiled_sql_missing"
    try:
        proj = _resolve_output_columns(compiled.read_text(encoding="utf-8"))
    except Exception as ex:
        return None, f"parse_error:{ex!r}"
    return {a for a, _ in proj if a}, ""


def _orphan_exception_warnings(project: str) -> list[list[Any]]:
    """
    Rows for exception_warnings.csv: exception (model, column) not backed by compiled output.

    Skips models with no compiled SQL (partial local runs). Synthetic exception ``column`` tokens
    used for compiled-missing waivers are ignored.
    """
    rows: list[list[Any]] = []
    aliases_by_model: dict[str, set[str]] = {}
    skipped_parse: set[str] = set()

    for model, column in _read_exception_pairs():
        if column.startswith("(compiled_sql_missing:") or column.startswith("(parse_error"):
            continue
        rel = f"{SAP_SQL_PREFIX}{model}.sql"
        src = _repo_root() / rel
        if not src.is_file():
            rows.append(
                [
                    model,
                    column,
                    f"missing source {rel} — remove stale exception from docs/exceptions/sap.yml",
                ]
            )
            continue
        compiled = _compiled_sql_path(project, rel)
        if not compiled.is_file():
            continue

        if model not in aliases_by_model and model not in skipped_parse:
            aliases, err = _aliases_from_compiled(project, model)
            if aliases is None:
                rows.append(
                    [
                        model,
                        column,
                        f"compiled SQL not parseable ({err}) — fix staging SQL or clean up exceptions",
                    ]
                )
                skipped_parse.add(model)
                continue
            aliases_by_model[model] = aliases

        if model in skipped_parse:
            continue

        if column not in aliases_by_model[model]:
            rows.append(
                [
                    model,
                    column,
                    "column not in compiled model output — remove stale exception from docs/exceptions/sap.yml",
                ]
            )
    return rows


def _sap_table_from_model(model: str) -> str:
    # stg_sap__vbak -> VBAK
    if not model.startswith("stg_sap__"):
        return ""
    rest = model[len("stg_sap__") :]
    base = rest.replace("_", " ").title().replace(" ", "_")
    return base.upper().replace("_", "") if len(base) <= 12 else rest.upper()


def _git_show(path_rel: str, ref: str) -> str | None:
    try:
        r = subprocess.run(
            ["git", "show", f"{ref}:{path_rel}"],
            cwd=_repo_root(),
            capture_output=True,
            text=True,
            check=False,
        )
        if r.returncode != 0:
            return None
        return r.stdout
    except OSError:
        return None


def _git_diff_names_in_hunks(path_rel: str, base_ref: str) -> set[str]:
    """Column aliases touched on +/- lines (heuristic)."""
    r = subprocess.run(
        ["git", "diff", f"{base_ref}...HEAD", "--", path_rel],
        cwd=_repo_root(),
        capture_output=True,
        text=True,
        check=False,
    )
    if r.returncode != 0:
        return set()
    touched: set[str] = set()
    for line in r.stdout.splitlines():
        if not line or line.startswith("@@") or line.startswith("diff "):
            continue
        if line[0] not in "+-":
            continue
        body = line[1:]
        for m in re.finditer(r"\bAS\s+([a-zA-Z_][a-zA-Z0-9_]*)\b", body, re.I):
            touched.add(m.group(1))
        for m in re.finditer(
            r"(?i)^\s*([a-zA-Z_][a-zA-Z0-9_]*)\s+AS\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*,",
            body,
        ):
            touched.add(m.group(2))
    return touched


def _collapse_jinja_if_else_keep_else_branch(sql_text: str) -> str:
    """
    ``{% if %} ... {% else %} ... {% endif %}`` → keep only the **else** branch body (first ``if`` + ``if``
    block + ``else`` tag removed). Needed so ``FROM`` is not followed by two ``{{ source() }}`` macros
    after generic tag stripping (which would break sqlglot and force noisy regex fallback).
    """
    return re.sub(
        r"\{%-?\s*if\s+[\s\S]*?%\}\s*[\s\S]*?\{%-?\s*else\s*-?%\}\s*",
        "",
        sql_text,
        flags=re.I,
    )


_SQL_CAST_TYPE_NAMES = frozenset(
    """integer bigint smallint tinyint int float real double decimal numeric boolean date time
    timestamp timestamp_ntz timestamp_ltz timestamp_tz varchar nvarchar char nchar string text
    binary varbinary variant object array""".split()
)


def _regex_rename_block_aliases(block: str) -> set[str]:
    """
    Legacy AS-alias extraction inside ``renamed`` / ``renamed_columns`` CTE. Skips ``AS foo`` when ``foo``
    is followed by ``(`` (e.g. ``as number(38,2)``) or when ``foo)`` closes a cast type token.
    """
    pat = re.compile(r"\bAS\s+([a-zA-Z_][a-zA-Z0-9_]*)\b(?!\s*\()", re.I)
    out: set[str] = set()
    for m in pat.finditer(block):
        name = m.group(1)
        tail = block[m.end() : min(len(block), m.end() + 32)].lstrip()
        if tail.startswith(")") and name.lower() in _SQL_CAST_TYPE_NAMES:
            continue
        out.add(name)
    return out


def _strip_jinja_sql_for_parse(sql_text: str) -> str:
    """
    Strip Jinja so Snowflake/sqlglot can parse dbt models. ``FROM {{ source(...) }}`` becomes a dummy
    subquery; other ``{{ ... }}`` become ``NULL`` (valid in projection lists).
    """
    s = _collapse_jinja_if_else_keep_else_branch(sql_text)
    s = re.sub(r"\{%-?[\s\S]*?-?%\}", " ", s)
    s = re.sub(r"(?is)\bFROM\s+\{\{[\s\S]*?\}\}", " FROM (SELECT 1) AS _dbt_src ", s)
    s = re.sub(r"(?is)\bJOIN\s+\{\{[\s\S]*?\}\}", " JOIN (SELECT 1) AS _dbt_join_src ", s)
    s = re.sub(r"\{\{[\s\S]*?\}\}", " NULL ", s)
    return s


def _extract_renamed_cte_aliases(sql_text: str) -> set[str]:
    """Strip Jinja (space-only), then parse renamed / renamed_columns CTE for output aliases via regex."""
    stripped = _collapse_jinja_if_else_keep_else_branch(sql_text)
    stripped = re.sub(r"\{%-?[\s\S]*?-?%\}", " ", stripped)
    stripped = re.sub(r"\{\{[\s\S]*?\}\}", " ", stripped)
    m = re.search(r"(?is)\b(renamed_columns|renamed)\s+AS\s*\(", stripped)
    if not m:
        return set()
    start = stripped.find("(", m.start())
    depth = 0
    i = start
    block_end = -1
    while i < len(stripped):
        c = stripped[i]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                block_end = i
                break
        i += 1
    if block_end < 0:
        return set()
    block = stripped[start + 1 : block_end]
    return _regex_rename_block_aliases(block)


def _compiled_sql_path(project: str, rel_model_sql: str) -> Path:
    # rel_model_sql: models/edw/staging/sap/foo.sql
    rel = rel_model_sql
    if rel.startswith("models/"):
        rel = rel[len("models/") :]
    return _repo_root() / "target" / "compiled" / project / "models" / rel


def _resolve_output_columns(sql_text: str) -> list[tuple[str, exp.Expression]]:
    """Resolve final output (alias, expression) from compiled SQL (Snowflake dialect)."""
    tree = parse_one(sql_text, read="snowflake")
    if isinstance(tree, exp.Insert):
        inner = tree.args.get("expression")
        if isinstance(inner, exp.Select):
            tree = inner
        else:
            return []
    if not isinstance(tree, exp.Select):
        return []

    ctes: dict[str, exp.Expression] = {}
    # sqlglot >=30 renamed the args key "with" -> "with_"; use find() for version-robust access.
    with_node = tree.find(exp.With)
    if isinstance(with_node, exp.With):
        for cte in with_node.expressions:
            ctes[cte.alias] = cte.this

    return _projections_from_select(tree, ctes)


def _projections_from_select(
    sel: exp.Select, ctes: dict[str, exp.Expression]
) -> list[tuple[str, exp.Expression]]:
    exps = list(sel.expressions)
    if len(exps) == 1 and isinstance(exps[0], exp.Star):
        # sqlglot >=30 renamed the args key "from" -> "from_"; use find() for version-robust access.
        frm = sel.find(exp.From)
        if frm and frm.this:
            tbl = frm.this
            if isinstance(tbl, exp.Table) and tbl.name in ctes:
                inner = ctes[tbl.name]
                if isinstance(inner, exp.Select):
                    return _projections_from_select(inner, ctes)
        return []

    out: list[tuple[str, exp.Expression]] = []
    for e in exps:
        if isinstance(e, exp.Star):
            continue
        if isinstance(e, exp.Alias):
            alias = e.alias
            inner = e.this
        elif isinstance(e, exp.Column):
            alias = e.name
            inner = e
        else:
            alias = getattr(e, "alias", None) or ""
            inner = e
        if alias:
            out.append((alias, inner))
    return out


def _base_output_aliases_from_source(base_src: str) -> set[str]:
    """
    Output column names from base-branch ``.sql`` using the same sqlglot resolution as compiled SQL.
    Falls back to regex extraction (legacy) if parsing fails or yields no aliases.
    """
    if not base_src.strip():
        return set()
    stripped = _strip_jinja_sql_for_parse(base_src)
    if not stripped.strip():
        return set()
    try:
        proj = _resolve_output_columns(stripped)
    except Exception:
        return _extract_renamed_cte_aliases(base_src)
    names = {a for a, _ in proj if a}
    if not names:
        return _extract_renamed_cte_aliases(base_src)
    return names


def _func_name(node: exp.Expression) -> str | None:
    if isinstance(node, exp.Anonymous):
        return node.this.upper() if node.this else None
    if isinstance(node, exp.Func):
        return node.sql_name().upper() if hasattr(node, "sql_name") else type(node).__name__.upper()
    return None


def _classify(alias: str, expr: exp.Expression) -> tuple[str, str]:
    """
    Returns (classification, sap_source_field_upper_or_empty).
    classification in: rename, cleaning, transformation

    ``sap_source_field`` is the SAP-ish column code(s) traced in the expression: filled for simple
    renames and single-column wraps; for ``CASE`` / multi-column expressions we still emit review rows
    but list the referenced base column(s) (comma-separated, sorted) when sqlglot finds them—never
    invented. Macro-only expressions (e.g. surrogate ``pk``) may stay empty.
    """
    if isinstance(expr, exp.Alias):
        return _classify(alias, expr.this)

    cols = [c for c in expr.find_all(exp.Column) if c.name]
    uniq = {c.name.upper() for c in cols}

    if isinstance(expr, exp.Column) and expr.name:
        return "rename", expr.name.upper()

    if len(uniq) == 1:
        only = next(iter(uniq))
        if isinstance(expr, exp.Case):
            return "transformation", only
        fn = _func_name(expr) if isinstance(expr, (exp.Anonymous, exp.Func)) else None
        if fn and fn in _CLEANING_NAMES:
            return "cleaning", only
        if isinstance(expr, (exp.Anonymous, exp.Func)):
            return "cleaning", only
        return "transformation", only

    if len(uniq) == 0:
        return "transformation", ""

    joined = ", ".join(sorted(uniq))
    return "transformation", joined


def _find_concept_by_source(columns: dict[str, Any], sf: str) -> tuple[str | None, dict | None]:
    u = sf.upper().strip()
    for canonical, meta in columns.items():
        if not isinstance(meta, dict):
            continue
        codes: set[str] = set()
        sfs = meta.get("source_fields")
        if isinstance(sfs, list):
            codes = {str(x).upper().strip() for x in sfs if x and isinstance(x, str) and str(x).strip()}
        if not codes and "source_field" in meta:
            sfo = meta.get("source_field")
            if isinstance(sfo, str) and sfo.strip():
                codes = {sfo.upper().strip()}
        if u in codes:
            return canonical, meta
    return None, None


def _find_concept_by_output(columns: dict[str, Any], name: str) -> tuple[str | None, dict | None]:
    for canonical, meta in columns.items():
        if not isinstance(meta, dict):
            continue
        if canonical == name:
            return canonical, meta
        als = meta.get("aliases") or []
        if isinstance(als, list) and name in als:
            return canonical, meta
    return None, None


def _allowed_outputs(canonical: str, meta: dict[str, Any]) -> set[str]:
    s = {canonical}
    if meta.get("flexible"):
        for a in meta.get("aliases") or []:
            if isinstance(a, str) and a.strip():
                s.add(a.strip())
    return s


def _write_csv(path: Path, header: list[str], rows: list[list[Any]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)


def _docs_readme_link(fragment: str = "") -> str:
    """
    URL for docs/README.md (SAP PR output guide). In GitHub Actions, uses GITHUB_REPOSITORY / GITHUB_SHA
    so sticky comments link to the doc at the commit under test; otherwise repo-relative for local runs.
    """
    repo = os.environ.get("GITHUB_REPOSITORY", "").strip()
    server = (os.environ.get("GITHUB_SERVER_URL") or "https://github.com").rstrip("/")
    sha = os.environ.get("GITHUB_SHA", "").strip()
    ref = sha or os.environ.get("GITHUB_REF_NAME", "").strip() or "main"
    suffix = f"#{fragment}" if fragment else ""
    if repo:
        return f"{server}/{repo}/blob/{ref}/docs/README.md{suffix}"
    return f"docs/README.md{suffix}"


def _md_table(
    title: str,
    header: list[str],
    rows: list[list[Any]],
    *,
    doc_anchor: str = "",
) -> str:
    title_md = f"### [{title}]({_docs_readme_link(doc_anchor)})" if doc_anchor else f"### {title}"
    if not rows:
        return f"{title_md}\n\n_(none)_\n"
    lines = [title_md, "", "| " + " | ".join(header) + " |", "| " + " | ".join("---" for _ in header) + " |"]
    for r in rows[:50]:
        cells = [str(c).replace("|", "\\|") for c in r]
        lines.append("| " + " | ".join(cells) + " |")
    if len(rows) > 50:
        lines.append(f"\n_…and {len(rows) - 50} more row(s)_")
    return "\n".join(lines) + "\n"


def _manual_review_reason_quicklinks() -> str:
    pairs = [
        ("flexible_alias", "sap-pr-reason-flexible-alias"),
        ("flexible_naming", "sap-pr-reason-flexible-naming"),
        ("not_in_glossary_rename", "sap-pr-reason-not-in-glossary-rename"),
        ("not_in_glossary_cleaning", "sap-pr-reason-not-in-glossary-cleaning"),
        ("not_in_glossary_derived", "sap-pr-reason-not-in-glossary-derived"),
    ]
    parts = [f"[`{k}`]({_docs_readme_link(frag)})" for k, frag in pairs]
    return "_Reason codes:_ " + " · ".join(parts) + "\n\n"


def run_check(
    paths: list[str],
    base_ref: str,
    out_dir: Path,
    *,
    ci_mode: bool,
    ci_diff_scoped: bool = True,
) -> int:
    project = _project_name()
    columns = _load_glossary()
    exceptions = _load_exceptions()

    failures: list[list[Any]] = []
    review: list[list[Any]] = []
    removed_rows: list[list[Any]] = []

    for rel in paths:
        rel = rel.strip().replace("\\", "/")
        if not rel.startswith(SAP_SQL_PREFIX) or not rel.endswith(".sql"):
            continue
        model = Path(rel).stem
        sap_table = _sap_table_from_model(model)
        compiled = _compiled_sql_path(project, rel)
        if not compiled.is_file():
            missing_token = f"(compiled_sql_missing:{rel})"
            if (model, missing_token) in exceptions:
                continue
            print(
                f"check_sap_column_naming: missing compiled SQL {compiled.relative_to(_repo_root())} "
                f"(run: dbt compile --select path:{SAP_SQL_PREFIX.rstrip('/')})",
                file=sys.stderr,
            )
            failures.append(
                [
                    model,
                    sap_table,
                    "",
                    "",
                    missing_token,
                ]
            )
            continue

        compiled_sql = compiled.read_text(encoding="utf-8")
        try:
            proj = _resolve_output_columns(compiled_sql)
        except Exception as ex:
            print(f"check_sap_column_naming: sqlglot parse failed {rel}: {ex}", file=sys.stderr)
            failures.append(
                [model, sap_table, "", "", f"(parse_error:{rel}:{ex})"]
            )
            continue

        head_map = {a: e for a, e in proj}
        head_aliases = set(head_map)

        base_src = _git_show(rel, base_ref) or ""
        base_aliases = _base_output_aliases_from_source(base_src) if base_src else set()

        removed = base_aliases - head_aliases
        for col in sorted(removed):
            if (model, col) in exceptions:
                continue
            removed_rows.append([model, sap_table, col])

        if ci_mode:
            if ci_diff_scoped:
                touched = _git_diff_names_in_hunks(rel, base_ref)
                to_check = (head_aliases - base_aliases) | (head_aliases & base_aliases & touched)
                if not base_src:
                    to_check = set(head_aliases)
            else:
                to_check = set(head_aliases)
        else:
            to_check = set(head_aliases)

        for alias in sorted(to_check):
            if alias not in head_map:
                continue
            if (model, alias) in exceptions:
                continue

            cls, sap_sf = _classify(alias, head_map[alias])
            concept_key, meta = (None, None)
            if sap_sf:
                concept_key, meta = _find_concept_by_source(columns, sap_sf)
            if concept_key is None:
                concept_key, meta = _find_concept_by_output(columns, alias)

            if concept_key is None:
                reason = {
                    "rename": "not_in_glossary_rename",
                    "cleaning": "not_in_glossary_cleaning",
                    "transformation": "not_in_glossary_derived",
                }[cls]
                review.append(
                    [
                        model,
                        sap_table,
                        sap_sf or "",
                        "",
                        "",
                        alias,
                        reason,
                    ]
                )
                continue

            flex = bool(meta.get("flexible"))
            allowed = _allowed_outputs(concept_key, meta)
            accepted_display = concept_key + (
                (" / " + ", ".join(meta.get("aliases") or [])) if flex else ""
            )

            if alias not in allowed:
                if flex:
                    review.append(
                        [
                            model,
                            sap_table,
                            sap_sf or "",
                            accepted_display,
                            "true",
                            alias,
                            "flexible_naming",
                        ]
                    )
                else:
                    failures.append(
                        [
                            model,
                            sap_table,
                            sap_sf or "",
                            concept_key,
                            alias,
                        ]
                    )
            else:
                if flex and alias != concept_key:
                    review.append(
                        [
                            model,
                            sap_table,
                            sap_sf or "",
                            accepted_display,
                            "true",
                            alias,
                            "flexible_alias",
                        ]
                    )

    fail_header = [
        "model_name",
        "sap_table",
        "sap_source_field",
        "accepted_name",
        "failing_name",
    ]

    rev_header = [
        "model_name",
        "sap_table",
        "sap_source_field",
        "accepted_name",
        "is_flexible",
        "column_for_review",
        "reason",
    ]
    rem_header = ["model_name", "sap_table", "removed_column"]
    exc_warn_header = ["model_name", "column", "message"]
    exception_warnings = _orphan_exception_warnings(project)

    _write_csv(out_dir / "failures.csv", fail_header, failures)
    _write_csv(out_dir / "review.csv", rev_header, review)
    _write_csv(out_dir / "removed.csv", rem_header, removed_rows)
    _write_csv(out_dir / "exception_warnings.csv", exc_warn_header, exception_warnings)

    for row in exception_warnings:
        print(
            f"check_sap_column_naming: WARNING exception cleanup: {row[0]!r} / {row[1]!r} — {row[2]}",
            file=sys.stderr,
        )

    pr_body = []
    pr_body.append("## SAP column naming check\n")
    pr_body.append(
        f"_Sections link to **[SAP PR output guide]({_docs_readme_link('sap-pr-comment-overview')})** "
        f"(`docs/README.md`)._\n\n"
    )
    pr_body.append(
        _md_table(
            "Hard failures (blocks merge)",
            fail_header,
            failures,
            doc_anchor="sap-pr-hard-failures",
        )
    )
    pr_body.append(
        _md_table(
            "Manual review",
            rev_header,
            review,
            doc_anchor="sap-pr-manual-review",
        )
    )
    pr_body.append(_manual_review_reason_quicklinks())
    pr_body.append(
        _md_table(
            "Removed columns (informational)",
            rem_header,
            removed_rows,
            doc_anchor="sap-pr-removed-columns",
        )
    )
    pr_body.append(
        _md_table(
            "Exception warnings (orphans / cleanup failures)",
            exc_warn_header,
            exception_warnings,
            doc_anchor="sap-pr-exception-warnings",
        )
    )
    (out_dir / "pr_comment.md").write_text("\n".join(pr_body), encoding="utf-8")

    if failures:
        print(f"check_sap_column_naming: FAILED ({len(failures)} hard failure(s))", file=sys.stderr)
        return 1
    print(
        f"check_sap_column_naming: OK — review={len(review)}, removed={len(removed_rows)}, "
        f"exception_warnings={len(exception_warnings)}"
    )
    return 0


# CI path list; diff_scoped_paths False → validate every output column on each selected model.
class _CiPathSelection(NamedTuple):
    paths: list[str]
    diff_scoped_paths: bool


def _all_stg_sap_sql_rel_paths() -> list[str]:
    return sorted(
        p.relative_to(_repo_root()).as_posix()
        for p in _sap_sql_dir().glob("*.sql")
        if p.name.startswith("stg_sap__")
    )


def _ci_parse_changed_file_paths(raw: str) -> list[str]:
    out: list[str] = []
    for part in re.split(r"[\s\n]+", raw):
        p = part.strip().replace("\\", "/")
        if not p:
            continue
        while p.startswith("./"):
            p = p[2:]
        out.append(p)
    return out


def _path_triggers_full_sap_naming_scan(rel: str) -> bool:
    """True if this changed path is SAP-only glossary or exceptions input to check_sap_column_naming."""
    return rel.startswith(SAP_GLOSSARY_SAP_PREFIX) or rel == SAP_EXCEPTIONS_REL


def _paths_from_ci() -> _CiPathSelection:
    raw = os.environ.get("CHANGED_FILES", "").strip()
    all_sql = _all_stg_sap_sql_rel_paths()
    changed = _ci_parse_changed_file_paths(raw) if raw else []
    if changed and any(_path_triggers_full_sap_naming_scan(p) for p in changed):
        return _CiPathSelection(all_sql, False)
    sql_paths = sorted({p for p in changed if p.startswith(SAP_SQL_PREFIX) and p.endswith(".sql")})
    if sql_paths:
        return _CiPathSelection(sql_paths, True)
    # Glossary/exceptions-only PRs (no staging .sql in CHANGED_FILES): check all SAP staging models.
    return _CiPathSelection(all_sql, False)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "models",
        nargs="*",
        help="Relative paths under models/edw/staging/sap/*.sql",
    )
    parser.add_argument(
        "--ci",
        action="store_true",
        help="Use CHANGED_FILES; glossary/exceptions paths force full stg_sap__ scan; else exit 0 if no SAP sql",
    )
    parser.add_argument(
        "--base-ref",
        default=os.environ.get("SAP_COLUMN_NAMING_BASE_REF", "origin/main"),
        help="Git ref for diff / git show (default origin/main)",
    )
    args = parser.parse_args()

    out_dir = Path(os.environ.get("SAP_COLUMN_NAMING_OUT", ".")).resolve()

    ci_diff_scoped = True
    if args.ci:
        sel = _paths_from_ci()
        paths = sel.paths
        ci_diff_scoped = sel.diff_scoped_paths
        if not paths:
            print("check_sap_column_naming: --ci no SAP staging models found — skip")
            project = _project_name()
            exc_warn_h = ["model_name", "column", "message"]
            exception_warnings = _orphan_exception_warnings(project)
            _write_csv(
                out_dir / "failures.csv",
                ["model_name", "sap_table", "sap_source_field", "accepted_name", "failing_name"],
                [],
            )
            _write_csv(
                out_dir / "review.csv",
                [
                    "model_name",
                    "sap_table",
                    "sap_source_field",
                    "accepted_name",
                    "is_flexible",
                    "column_for_review",
                    "reason",
                ],
                [],
            )
            _write_csv(out_dir / "removed.csv", ["model_name", "sap_table", "removed_column"], [])
            _write_csv(out_dir / "exception_warnings.csv", exc_warn_h, exception_warnings)
            pr_skip = [
                "## SAP column naming check\n",
                f"_Sections link to **[SAP PR output guide]({_docs_readme_link('sap-pr-comment-overview')})** "
                f"(`docs/README.md`)._\n",
                "\n_(no `models/edw/staging/sap/stg_sap__*.sql` models found — naming check skipped; exception orphan scan still ran.)_\n",
                _md_table(
                    "Exception warnings (orphans / cleanup — does not block merge)",
                    exc_warn_h,
                    exception_warnings,
                    doc_anchor="sap-pr-exception-warnings",
                ),
            ]
            (out_dir / "pr_comment.md").write_text("\n".join(pr_skip), encoding="utf-8")
            for row in exception_warnings:
                print(
                    f"check_sap_column_naming: WARNING exception cleanup: {row[0]!r} / {row[1]!r} — {row[2]}",
                    file=sys.stderr,
                )
            sys.exit(0)
    else:
        paths = list(args.models)
        if not paths:
            parser.error("pass model sql path(s) or use --ci with CHANGED_FILES")
        for p in paths:
            p_norm = p.replace("\\", "/")
            if not p_norm.startswith(SAP_SQL_PREFIX):
                parser.error(f"path must start with {SAP_SQL_PREFIX}: {p}")

    code = run_check(
        paths,
        args.base_ref,
        out_dir,
        ci_mode=args.ci,
        ci_diff_scoped=ci_diff_scoped,
    )
    sys.exit(code)


if __name__ == "__main__":
    main()
