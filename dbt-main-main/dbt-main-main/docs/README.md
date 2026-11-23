# SAP staging naming & CI

This `docs/` tree holds the **SAP-only** contract files that power column-naming checks for `models/edw/staging/sap/stg_sap__*.sql`. The glossary and exceptions are **hand-maintained**; nothing in the repo auto-generates them.

For **step-by-step GitHub workflow** behavior (profiles, artifacts, sticky comments), see [`.github/workflows/README.md`](../.github/workflows/README.md). For **hands-on PR demos** (failures, review rows, exceptions), see [`glossaries/sap/CI_PR_DEMOS.md`](glossaries/sap/CI_PR_DEMOS.md).

<a id="sap-pr-comment-overview"></a>

## PR comment and CSV reference

The **SAP column naming** workflow uploads CSVs and posts a sticky PR comment built by `check_sap_column_naming.py`. Section **titles in the comment are links** back to this page; **Manual review** also lists quick links for each **`reason`** code.

| Sticky section / artifact | Fails the job? | Purpose |
|---------------------------|----------------|---------|
| [Hard failures](#sap-pr-hard-failures) | **Yes** (`exit 1`) | Non‑flexible output name disagrees with the glossary; must fix or add a scoped exception. |
| [Manual review](#sap-pr-manual-review) | No | Glossary-aligned review rows (`review.csv`): aliases, flexible naming, or columns the checker could not map to a concept. |
| [Removed columns](#sap-pr-removed-columns) | No | Columns present on `origin/<base>` but gone in the PR head (`removed.csv`). |
| [Exception warnings](#sap-pr-exception-warnings) | No | Orphan or stale rows in `docs/exceptions/sap.yml` vs compiled SQL (`exception_warnings.csv`). |

<a id="sap-pr-hard-failures"></a>

### Hard failures (blocks merge)

- **CSV:** `failures.csv`.
- **Meaning:** For a glossary concept with **`flexible: false`**, the staged output column name is neither the canonical key nor an allowed alias. CI treats this as a contract break.
- **Fix:** Rename the SQL/YAML output to the canonical name, set **`flexible: true`** and add an **`aliases`** entry if a second name is intentional, or add a narrow **`docs/exceptions/sap.yml`** row for that `(model, column)` (exceptions do not extend the glossary).

<a id="sap-pr-manual-review"></a>

### Manual review

- **CSV:** `review.csv`.
- **Does not block merge** — use for data modeling / glossary follow‑up.

Columns in the table:

| Column | Meaning |
|--------|---------|
| `model_name` | dbt model (e.g. `stg_sap__ekpo`). |
| `sap_table` | SAP table inferred from the model name. |
| `sap_source_field` | SAP column name(s) sqlglot finds inside the projection expression (uppercase). Simple ``field AS alias`` fills a single code; ``CASE`` / multi-column logic lists one code (when unambiguous) or comma-separated codes; macro-only expressions (e.g. surrogate ``pk``) may stay empty. |
| `accepted_name` | Canonical glossary key, sometimes with ` / ` and alias list when the concept is flexible. |
| `is_flexible` | `true` / empty from glossary metadata. |
| `column_for_review` | Output alias as it appears in compiled SQL. |
| `reason` | One of the codes below (PR comment includes quick links to each). |

<a id="sap-pr-reason-flexible-alias"></a>

#### `flexible_alias`

The column maps to a **`flexible: true`** concept and the output name is an **approved** entry in **`aliases`** (not the canonical key). No action required unless you want to standardize on the canonical name.

<a id="sap-pr-reason-flexible-naming"></a>

#### `flexible_naming`

The column maps to a flexible concept, but the output name is **not** the canonical key and **not** in **`aliases`**. Add the alias to `columns.yml` or rename the column to an allowed name.

<a id="sap-pr-reason-not-in-glossary-rename"></a>

#### `not_in_glossary_rename`

The expression is classified as a **direct rename** of a single SAP column (`field AS output`), but that output is not covered by glossary **`source_fields`** / **`source_field`** or by name/alias lookup. Add or adjust a glossary entry, or fix the mapping.

<a id="sap-pr-reason-not-in-glossary-cleaning"></a>

#### `not_in_glossary_cleaning`

The expression looks like a **single-column wrap** (e.g. cast/trim) the checker treats as “cleaning,” and the output name is not in the glossary. Often needs a glossary concept or a documented alias.

<a id="sap-pr-reason-not-in-glossary-derived"></a>

#### `not_in_glossary_derived`

The expression is treated as **derived** (multiple sources, CASE, literals, `pk`, etc.) and the output name does not match a glossary concept by name/alias. Add a glossary row or exception if the name should be approved.

<a id="sap-pr-removed-columns"></a>

### Removed columns (informational)

- **CSV:** `removed.csv`.
- **Meaning:** Compared to `origin/<base>`, these output aliases existed on the **base** model’s final `SELECT` list (resolved with **sqlglot** on Jinja-stripped `.sql`, same idea as compiled SQL) and are **absent** on the PR head. Stripping collapses common ``{% if %} … {% else %} … {% endif %}`` patterns around ``{{ source() }}`` to the **else** branch so the file still parses; if parsing fails, a hardened regex is used (it ignores ``as number(38,2)``-style cast targets). Often intentional refactors; confirms nothing dropped by accident.

<a id="sap-pr-exception-warnings"></a>

### Exception warnings (orphans / cleanup — does not block merge)

- **CSV:** `exception_warnings.csv`.
- **Meaning:** A row in **`docs/exceptions/sap.yml`** names a `(model, column)` that does not appear in that model’s **compiled** output (removed column, renamed output, typo in the exception file, or model not compiled). Remove or update stale exception rows so waivers stay accurate.

## What lives where

| Path | Role |
|------|------|
| [`glossaries/sap/columns.yml`](glossaries/sap/columns.yml) | Project-wide glossary: canonical column names, SAP `source_fields`, `flexible` / `aliases`, descriptions. Consumed by `validate_sap_glossary_yaml.py` and `check_sap_column_naming.py`. |
| [`exceptions/sap.yml`](exceptions/sap.yml) | Per-`(model, column)` waivers only; does **not** add glossary concepts or change project-wide keys. |
| [`glossaries/sap/CI_PR_DEMOS.md`](glossaries/sap/CI_PR_DEMOS.md) | Optional recipes to exercise CI like a real contributor. |

## How `check_sap_column_naming.py --ci` chooses scope

In pull requests, the workflow passes a space-separated `CHANGED_FILES` list (from `trilom/file-changes-action`). The script then picks **which** `stg_sap__*.sql` files to analyze and whether to use **diff-scoped** column checks (only columns touched in the git diff vs base) or **full-column** checks on every output column in each selected model.

| What changed in the PR (`CHANGED_FILES`) | Models checked | Column check mode |
|------------------------------------------|----------------|-------------------|
| Any path under **`docs/glossaries/sap/`** (e.g. `columns.yml`, docs in that folder) | **All** `stg_sap__*.sql` | **Full** (every output column) |
| **`docs/exceptions/sap.yml`** | **All** `stg_sap__*.sql` | **Full** |
| Glossary and/or exceptions **and** one or more staging `.sql` files | **Still all** models | **Full** |
| **Only** `models/edw/staging/sap/*.sql` (no glossary / exception paths above) | **Only** those changed staging files | **Diff-scoped** (plus special cases when base has no SQL) |

**Why:** Glossary and exception edits can invalidate naming or waivers **across the whole SAP staging fleet**. Restricting checks to “only the `.sql` files in the diff” would miss violations on models the PR did not touch.

**Workflow note:** `sap-column-naming.yml` still runs `dbt compile --select path:models/edw/staging/sap` so compiled SQL exists for every model before the checker runs.

## Glossary (`columns.yml`)

- **`source_fields`** (or legacy **`source_field`**): upstream SAP field name(s); when `flexible: false`, the glossary key is the default dbt output name.
- **Uniqueness:** each SAP technical code may appear under **only one** canonical key in `columns.yml` (enforced by `validate_sap_glossary_yaml.py`). Same code, different business labels → **one** key with **`flexible: true`** and **`aliases`**, not two entries listing the same SAP field.
- **`flexible: true`** + **`aliases`**: other approved output names for the same concept.
- **`description`**: required, non-empty in CI; business / technical meaning for reviewers.

Validate from repo root:

```bash
python .github/workflows/scripts/validate_sap_glossary_yaml.py
```

## Exceptions (`docs/exceptions/sap.yml`)

Narrow waivers for a specific output column on a specific model. CI also emits **`exception_warnings.csv`** when an exception’s `(model, column)` no longer appears in compiled SQL (cleanup reminder; does not fail the job).

## After editing staging SQL

From repo root (after `dbt deps` if needed):

```bash
dbt compile --select path:models/edw/staging/sap
python .github/workflows/scripts/check_sap_column_naming.py models/edw/staging/sap/<model>.sql
```

Automated tests: `python -m pytest tests/test_sap_column_naming.py -q` (see also `tests/test_validate_sap_glossary_yaml.py` for glossary YAML rules).
