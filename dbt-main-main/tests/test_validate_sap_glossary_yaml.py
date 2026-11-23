"""Unit tests for validate_sap_glossary_yaml.py (glossary shape + SAP source uniqueness)."""
from __future__ import annotations

import importlib.util
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[1]
VALIDATE_SCRIPT = REPO_ROOT / ".github/workflows/scripts" / "validate_sap_glossary_yaml.py"
CHECK_SCRIPT = REPO_ROOT / ".github/workflows/scripts" / "check_sap_column_naming.py"


def _load_validate_mod():
    spec = importlib.util.spec_from_file_location("validate_sap_glossary_yaml", VALIDATE_SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader
    spec.loader.exec_module(mod)
    return mod


def _load_check_mod():
    spec = importlib.util.spec_from_file_location("check_sap_column_naming", CHECK_SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader
    spec.loader.exec_module(mod)
    return mod


def _col_sfs(*codes: str) -> dict:
    return {
        "description": "test description",
        "flexible": False,
        "source_fields": list(codes),
    }


def _col_sf(code: str) -> dict:
    return {
        "description": "test description",
        "flexible": False,
        "source_field": code,
    }


def test_glossary_unique_source_fields_passes() -> None:
    v = _load_validate_mod()
    data = {
        "schema_version": 2,
        "columns": {
            "accounting_document_id": _col_sfs("BELNR"),
            "material_id": _col_sfs("MATNR"),
        },
    }
    v._validate_glossary(data)


def test_glossary_duplicate_source_field_across_keys_fails() -> None:
    v = _load_validate_mod()
    data = {
        "schema_version": 2,
        "columns": {
            "accounting_document_id": _col_sfs("BELNR"),
            "material_document_id": _col_sfs("BELNR"),
        },
    }
    with pytest.raises(SystemExit):
        v._validate_glossary(data)


def test_glossary_duplicate_legacy_source_field_fails() -> None:
    v = _load_validate_mod()
    data = {
        "schema_version": 2,
        "columns": {
            "store_number": _col_sf("WERKS"),
            "plant": _col_sf("WERKS"),
        },
    }
    with pytest.raises(SystemExit):
        v._validate_glossary(data)


def test_find_concept_by_source_uses_legacy_source_field() -> None:
    """Checker resolves SAP code from singular source_field when source_fields is absent."""
    c = _load_check_mod()
    columns = {
        "accounting_document_id": {
            "description": "x",
            "flexible": False,
            "source_field": "BELNR",
        }
    }
    key, meta = c._find_concept_by_source(columns, "BELNR")
    assert key == "accounting_document_id"
    assert meta is not None
