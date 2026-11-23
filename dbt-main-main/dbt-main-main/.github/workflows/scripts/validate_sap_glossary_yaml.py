#!/usr/bin/env python3
"""
Validate SAP glossary YAML: columns.yml and exceptions (manual source of truth).

Also enforces global uniqueness of SAP source codes across all glossary entries so CI
naming lookup is never ambiguous.

- docs/glossaries/sap/columns.yml
- docs/exceptions/sap.yml

Usage (repo root):
    python .github/workflows/scripts/validate_sap_glossary_yaml.py
    python .github/workflows/scripts/validate_sap_glossary_yaml.py --ci
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path
from typing import Any

import yaml

REPO_ROOT = Path(__file__).resolve().parents[3]
SAP_GLOSSARY_DIR = REPO_ROOT / "docs" / "glossaries" / "sap"
GLOSSARY_PATH = SAP_GLOSSARY_DIR / "columns.yml"
EXCEPTIONS_PATH = REPO_ROOT / "docs" / "exceptions" / "sap.yml"

_DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")

_ALLOWED_GLOSSARY_TOP = frozenset(
    {
        "schema_version",
        "columns",
    }
)

_ALLOWED_COLUMN_META = frozenset(
    {
        "description",
        "flexible",
        "source_field",
        "source_fields",
        "aliases",
    }
)


def _err(msg: str) -> None:
    print(f"validate_sap_glossary_yaml: {msg}", file=sys.stderr)


def _load_yaml(path: Path) -> dict[str, Any]:
    if not path.is_file():
        _err(f"missing file: {path.relative_to(REPO_ROOT)}")
        sys.exit(1)
    with path.open(encoding="utf-8") as f:
        data = yaml.safe_load(f)
    if not isinstance(data, dict):
        _err(f"{path.name}: root must be a mapping")
        sys.exit(1)
    return data


def _validate_glossary(data: dict[str, Any]) -> None:
    ver = data.get("schema_version")
    if not isinstance(ver, int) or ver < 1:
        _err("columns.yml: schema_version must be a positive integer")
        sys.exit(1)

    columns = data.get("columns")
    if columns is None:
        _err("columns.yml: missing top-level 'columns'")
        sys.exit(1)
    if not isinstance(columns, dict):
        _err("columns.yml: 'columns' must be a mapping")
        sys.exit(1)

    unknown = set(data.keys()) - _ALLOWED_GLOSSARY_TOP
    if unknown:
        _err(f"columns.yml: unknown top-level keys: {sorted(unknown)}")
        sys.exit(1)

    for key, meta in columns.items():
        if not isinstance(key, str) or not key.strip():
            _err("columns.yml: each column key must be a non-empty string")
            sys.exit(1)
        if not isinstance(meta, dict):
            _err(f"columns.yml: column {key!r}: value must be a mapping")
            sys.exit(1)

        desc = meta.get("description")
        if desc is not None and (not isinstance(desc, str) or not desc.strip()):
            _err(
                f"columns.yml: column {key!r}: description must be a non-empty string when provided"
            )
            sys.exit(1)

        flex = meta.get("flexible", False)
        if not isinstance(flex, bool):
            _err(f"columns.yml: column {key!r}: flexible must be a boolean")
            sys.exit(1)

        has_sf = "source_field" in meta
        has_sfs = "source_fields" in meta
        if has_sf and has_sfs:
            _err(
                f"columns.yml: column {key!r}: use either source_field or source_fields, not both"
            )
            sys.exit(1)
        if not has_sf and not has_sfs:
            _err(
                f"columns.yml: column {key!r}: missing source_field or source_fields"
            )
            sys.exit(1)

        if has_sfs:
            sfs = meta.get("source_fields")
            if not isinstance(sfs, list) or len(sfs) == 0:
                _err(
                    f"columns.yml: column {key!r}: source_fields must be a non-empty list"
                )
                sys.exit(1)
            for s in sfs:
                if not isinstance(s, str) or not s.strip():
                    _err(
                        f"columns.yml: column {key!r}: each source_fields item must be "
                        "a non-empty string"
                    )
                    sys.exit(1)
        else:
            sf = meta.get("source_field")
            if sf is not None and (not isinstance(sf, str) or not sf.strip()):
                _err(
                    f"columns.yml: column {key!r}: source_field must be null/omitted "
                    "or a non-empty string"
                )
                sys.exit(1)

        aliases = meta.get("aliases")
        if flex:
            if not isinstance(aliases, list) or len(aliases) == 0:
                _err(
                    f"columns.yml: column {key!r}: flexible: true requires "
                    "non-empty aliases list"
                )
                sys.exit(1)
            for a in aliases:
                if not isinstance(a, str) or not a.strip():
                    _err(f"columns.yml: column {key!r}: each alias must be a non-empty string")
                    sys.exit(1)
            if key in aliases:
                _err(
                    f"columns.yml: column {key!r}: canonical key must not appear in aliases "
                    "(use aliases for alternates only)"
                )
                sys.exit(1)
        else:
            if aliases is not None and aliases != []:
                _err(
                    f"columns.yml: column {key!r}: flexible: false must omit aliases "
                    "or use []"
                )
                sys.exit(1)

        extra = set(meta.keys()) - _ALLOWED_COLUMN_META
        if extra:
            _err(f"columns.yml: column {key!r}: unknown keys: {sorted(extra)}")
            sys.exit(1)

    # Each SAP technical field must appear under at most one canonical key (avoids ambiguous
    # first-match behavior in check_sap_column_naming._find_concept_by_source). Same field
    # across contexts → one canonical + flexible + aliases, not two keys listing the same code.
    seen_codes: dict[str, str] = {}
    for key, meta in columns.items():
        if not isinstance(meta, dict):
            continue
        codes: list[str] = []
        has_sf = "source_field" in meta
        has_sfs = "source_fields" in meta
        if has_sfs:
            sfs = meta.get("source_fields")
            if isinstance(sfs, list):
                for s in sfs:
                    if isinstance(s, str) and s.strip():
                        codes.append(s.upper().strip())
        elif has_sf:
            sf = meta.get("source_field")
            if isinstance(sf, str) and sf.strip():
                codes.append(sf.upper().strip())
        for code in codes:
            if code in seen_codes:
                prev = seen_codes[code]
                if prev != key:
                    _err(
                        f"columns.yml: source field {code!r} is listed under both "
                        f"{prev!r} and {key!r} — each SAP source field must map to exactly "
                        "one canonical glossary key (use flexible + aliases for alternates)."
                    )
                    sys.exit(1)
            seen_codes[code] = key


def _validate_exceptions(data: dict[str, Any]) -> None:
    ver = data.get("schema_version")
    if not isinstance(ver, int) or ver < 1:
        _err("exceptions/sap.yml: schema_version must be a positive integer")
        sys.exit(1)

    exc = data.get("exceptions")
    if exc is None:
        _err("exceptions/sap.yml: missing top-level 'exceptions'")
        sys.exit(1)
    if not isinstance(exc, list):
        _err("exceptions/sap.yml: 'exceptions' must be a list")
        sys.exit(1)

    unknown = set(data.keys()) - {"schema_version", "exceptions"}
    if unknown:
        _err(f"exceptions/sap.yml: unknown top-level keys: {sorted(unknown)}")
        sys.exit(1)

    required = ("model", "column", "reason", "approved_by", "approved_date")
    for i, row in enumerate(exc):
        if not isinstance(row, dict):
            _err(f"exceptions/sap.yml: item {i}: must be a mapping")
            sys.exit(1)
        for field in required:
            val = row.get(field)
            if not isinstance(val, str) or not val.strip():
                _err(
                    f"exceptions/sap.yml: item {i}: {field!r} must be a non-empty string"
                )
                sys.exit(1)
        if not _DATE_RE.match(row["approved_date"].strip()):
            _err(
                f"exceptions/sap.yml: item {i}: approved_date must be YYYY-MM-DD"
            )
            sys.exit(1)
        extra = set(row.keys()) - set(required)
        if extra:
            _err(
                f"exceptions/sap.yml: item {i}: unknown keys: {sorted(extra)}"
            )
            sys.exit(1)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--ci",
        action="store_true",
        help=argparse.SUPPRESS,
    )
    parser.parse_args()

    _validate_glossary(_load_yaml(GLOSSARY_PATH))
    _validate_exceptions(_load_yaml(EXCEPTIONS_PATH))

    print(
        "validate_sap_glossary_yaml: OK —",
        f"{GLOSSARY_PATH.relative_to(REPO_ROOT)}, {EXCEPTIONS_PATH.relative_to(REPO_ROOT)}",
    )


if __name__ == "__main__":
    main()
