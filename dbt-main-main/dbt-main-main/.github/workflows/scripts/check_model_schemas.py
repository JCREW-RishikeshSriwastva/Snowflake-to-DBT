#!/usr/bin/env python3
"""
Fail if model SQL files have no +schema ancestor in dbt_project.yml (models.<project>)
and no inline {{ config(..., schema=...) }}.

Avoids relations materializing to target.schema (UNASSIGNED in CI profile).

Enhancements vs. first version (validation checklist):
- Project key: read `name` from dbt_project.yml (models.<name>); no hardcoded project.
- Inline schema: multiline / whitespace-tolerant `{{ config( ... schema= ) }}`; paren depth +
  quoted strings so nested calls and strings do not false-negative.
- +schema values: None, null, blanks, and explicit empty +schema invalidate (do not pass).
- Fallback: checks sibling model properties yml for models[].config.schema when needed.
- CI entry: `--ci` + CHANGED_FILES env only (no shell grep/xargs).
- Full scan: if dbt_project.yml is in CHANGED_FILES, validate every models/**/*.sql.
- Debug: `CHANGED_FILES=... python ... --ci -v` prints mode (full|incremental|empty) and count.
"""
from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parents[3]
DBT_PROJECT = (REPO_ROOT / "dbt_project.yml").resolve()

# Start of a Jinja expression that opens config( — whitespace / strip markers tolerated.
_CONFIG_CALL_OPEN = re.compile(
    r"\{\{\s*-?\s*config\s*\(",
    re.IGNORECASE | re.MULTILINE,
)


def load_project_models_config() -> tuple[dict, str]:
    if not DBT_PROJECT.is_file():
        print(f"error: {DBT_PROJECT} not found", file=sys.stderr)
        sys.exit(1)
    with DBT_PROJECT.open(encoding="utf-8") as f:
        data = yaml.safe_load(f) or {}
    project_name = data.get("name")
    if not project_name or not str(project_name).strip():
        print("error: dbt_project.yml missing top-level 'name' key", file=sys.stderr)
        sys.exit(1)
    project_name = str(project_name).strip()
    models_cfg = (data.get("models") or {}).get(project_name)
    if not isinstance(models_cfg, dict):
        print(
            f"error: dbt_project.yml has no models.{project_name} mapping",
            file=sys.stderr,
        )
        sys.exit(1)
    return models_cfg, project_name


def _coerce_schema_value(raw: object) -> str | None:
    """None / null / blank strings are treated as no schema; non-strings normalized safely."""
    if raw is None:
        return None
    if isinstance(raw, bool):
        # YAML booleans should not appear for +schema; never treat as a valid name.
        return None
    if isinstance(raw, (int, float)):
        s = str(raw).strip()
        return s if s else None
    if isinstance(raw, str):
        s = raw.strip()
        return s if s else None
    return None


def _schema_from_node(node: dict) -> str | None | object:
    """
    If +schema is absent, return _MISSING.
    If present and non-blank, return str.
    If present and blank/null, return None (invalidates inherited schema for this path).
    """
    if "+schema" not in node:
        return _MISSING
    return _coerce_schema_value(node["+schema"])


_MISSING = object()


def find_schema(models_config: dict, path_parts: list[str]) -> str | None:
    """Return last effective +schema walking path_parts under models.<project>."""
    last_schema: str | None = None
    root_val = _schema_from_node(models_config)
    if root_val is not _MISSING:
        last_schema = root_val  # None or str

    current: object = models_config
    for part in path_parts:
        if not isinstance(current, dict) or part not in current:
            break
        child = current[part]
        if not isinstance(child, dict):
            break
        current = child
        sv = _schema_from_node(child)
        if sv is not _MISSING:
            last_schema = sv
    return last_schema


def path_parts_under_models(sql_path: Path) -> list[str] | None:
    try:
        rel = sql_path.resolve().relative_to((REPO_ROOT / "models").resolve())
    except ValueError:
        return None
    return list(rel.parts[:-1])


def _schema_from_model_properties_yml(sql_path: Path) -> str | None:
    """
    Read model properties yml files in the same directory and look for:
      models:
        - name: <sql stem>
          config:
            schema: <value>
    Returns normalized schema or None.
    """
    model_name = sql_path.stem
    for candidate in sorted(sql_path.parent.glob("*.yml")) + sorted(sql_path.parent.glob("*.yaml")):
        try:
            payload = yaml.safe_load(candidate.read_text(encoding="utf-8")) or {}
        except (OSError, yaml.YAMLError):
            continue
        models = payload.get("models")
        if not isinstance(models, list):
            continue
        for model in models:
            if not isinstance(model, dict):
                continue
            if str(model.get("name", "")).strip() != model_name:
                continue
            cfg = model.get("config")
            if not isinstance(cfg, dict):
                continue
            return _coerce_schema_value(cfg.get("schema"))
    return None


def has_inline_schema_config(text: str) -> bool:
    """
    True if an outer {{ config(...) }} expression assigns schema= at top-level call depth.
    Tolerates {{-, newlines, extra whitespace; skips quoted strings for paren depth.
    """
    for m in _CONFIG_CALL_OPEN.finditer(text):
        i = m.end()
        depth = 1
        n = len(text)
        while i < n and depth > 0:
            c = text[i]
            if c in ('"', "'"):
                quote = c
                i += 1
                while i < n:
                    if text[i] == "\\":
                        i += min(2, n - i)
                        continue
                    if text[i] == quote:
                        i += 1
                        break
                    i += 1
                continue
            if depth == 1 and re.match(r"schema\s*=", text[i:], re.IGNORECASE):
                return True
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
            i += 1
    return False


def _all_model_sql_paths() -> list[str]:
    root = REPO_ROOT / "models"
    if not root.is_dir():
        return []
    return sorted(str(p.relative_to(REPO_ROOT)) for p in root.rglob("*.sql") if p.is_file())


def _normalize_changed_path(entry: str) -> Path | None:
    e = entry.strip()
    if not e:
        return None
    p = Path(e)
    if not p.is_absolute():
        p = (REPO_ROOT / p).resolve()
    else:
        p = p.resolve()
    return p


def collect_sql_paths_for_ci() -> tuple[list[str], str]:
    """
    From CHANGED_FILES (space-separated, relative to repo root as trilom/file-changes-action emits).
    If dbt_project.yml changed, validate every model SQL file.

    Returns (paths, mode) where mode is:
      "empty" — no CHANGED_FILES / nothing to do
      "full" — dbt_project.yml was among changed files; all models/**/*.sql
      "incremental" — only changed paths under models/ that are .sql files
    """
    raw = os.environ.get("CHANGED_FILES", "")
    if not raw.strip():
        return [], "empty"

    changed: list[Path] = []
    for part in raw.split():
        pr = _normalize_changed_path(part)
        if pr is not None:
            changed.append(pr)

    if any(pr == DBT_PROJECT for pr in changed):
        return _all_model_sql_paths(), "full"

    out: list[str] = []
    seen: set[str] = set()
    for pr in changed:
        if not pr.is_file():
            continue
        try:
            rel = pr.relative_to(REPO_ROOT)
        except ValueError:
            continue
        s = rel.as_posix()
        if s.startswith("models/") and Path(s).suffix.lower() == ".sql":
            if s not in seen:
                seen.add(s)
                out.append(s)
    return sorted(out), "incremental"


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Ensure model paths have dbt_project +schema or inline config(schema=...).",
    )
    parser.add_argument(
        "--ci",
        action="store_true",
        help="Read file list from CHANGED_FILES; full scan if dbt_project.yml changed.",
    )
    parser.add_argument(
        "-v",
        "--verbose",
        action="store_true",
        help="Print scan mode and file count to stderr (debug CI / full vs incremental).",
    )
    parser.add_argument(
        "sql_files",
        nargs="*",
        help="Model .sql paths (typically under models/). Ignored when --ci is set.",
    )
    args = parser.parse_args()

    scan_mode = "cli"
    if args.ci:
        sql_files, scan_mode = collect_sql_paths_for_ci()
    else:
        sql_files = list(args.sql_files)

    if args.verbose:
        print(
            f"[check_model_schemas] mode={scan_mode} files_to_check={len(sql_files)}",
            file=sys.stderr,
        )

    if not sql_files:
        return

    models_cfg, project_name = load_project_models_config()
    failures: list[str] = []

    for raw in sql_files:
        if Path(raw).suffix.lower() != ".sql":
            continue
        path_arg = Path(raw)
        path = path_arg.resolve() if path_arg.is_absolute() else (REPO_ROOT / raw).resolve()
        if not path.is_file():
            failures.append(f"{raw} (file not found)")
            continue

        parts = path_parts_under_models(path)
        if parts is None:
            continue

        try:
            text = path.read_text(encoding="utf-8")
        except OSError as exc:
            failures.append(f"{raw} (read error: {exc})")
            continue

        if has_inline_schema_config(text):
            continue

        schema = find_schema(models_cfg, parts)
        if schema is None:
            schema = _schema_from_model_properties_yml(path)

        if schema is None:
            failures.append(
                f"{raw} — no valid +schema in models.{project_name} ancestry for "
                f"{'/'.join(parts) or '(model at models root)'} and no inline config(schema=...) "
                "or model config.schema in yml"
            )

    if failures:
        print(
            "The following model(s) would use target.schema only (e.g. UNASSIGNED in CI):\n",
            file=sys.stderr,
        )
        for line in failures:
            print(f"  - {line}", file=sys.stderr)
        print(
            "\nFix: add a non-empty +schema under the appropriate folder hierarchy in dbt_project.yml "
            f"(models.{project_name}.…), set schema in {{{{ config(schema=…) }}}} in the model, "
            "or set models[].config.schema in the model properties yml.",
            file=sys.stderr,
        )
        sys.exit(1)


if __name__ == "__main__":
    main()
