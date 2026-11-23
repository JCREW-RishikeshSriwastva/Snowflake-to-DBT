# SAP column naming CI — real PR patterns (then remove throwaway work)

Use this when you need to **prove** `sap-column-naming.yml` in GitHub Actions the same way a real contributor would. After validation, **revert** throwaway branches/commits and merge only the stable workflow + glossary.

**Path trigger:** the workflow runs on `docs/glossaries/sap/**` (for example **`columns.yml`**). There is **no** top-level `docs/glossaries/sap.yml` in this repo—if your ticket says `sap.yml`, read that as “anything under the SAP glossary folder.”

**What the job does:** `dbt compile --select path:models/edw/staging/sap` → `check_sap_column_naming.py --ci` → uploads `failures.csv`, `review.csv`, `removed.csv`, `exception_warnings.csv` (orphan exception rows vs compiled SQL — **warnings only**), `pr_comment.md` → **sticky PR comment** → fails the job only if `failures.csv` has rows.

---

## 1) Non-flexible rename → `failures.csv`, job **fails** (real)

**When it happens:** Someone maps a SAP field to an output name that is **not** the glossary canonical name and **not** an allowed flexible alias.

**Real hard failure (production staging model):** wrong output names only **fail** the job when the glossary row is **`flexible: false`**. For example, **`sales_document_id`** (VBELN) is **`flexible: true`** with aliases — a bad VBELN alias shows up under **Manual review** as **`flexible_naming`**, not **Hard failures**.

For a **hard failure** on VBAK, use a **non-flexible** field, e.g. **`AUART` → canonical `sales_document_type`**: change `auart AS sales_document_type` to `auart AS sales_doc_type_wrong_ci` and align **`_stg_sap__vbak.yml`**. **`failures.csv`** then lists accepted `sales_document_type` and the wrong alias. **Revert SQL + YAML before merge.**

**Which models run:** If `CHANGED_FILES` includes anything under **`docs/glossaries/sap/`** or **`docs/exceptions/sap.yml`**, CI checks **all** `stg_sap__*.sql` with **full-column** validation (even when the PR also lists only one staging file). If the PR changes **only** SAP staging `.sql` files (no glossary / exception paths), only those files are checked, with **diff-scoped** columns vs base. If the PR changes **no** SAP `.sql`, all models run (same as glossary-only PRs).

---

## 2) Approved flexible alias → CI **passes**, row in **`review.csv`** (real)

**When it happens:** Source maps to a **`flexible: true`** concept and the output uses an **approved alias** from `aliases` (not the canonical key).

**Real examples already in the repo:** e.g. `stg_sap__mseg.sql` (`dmbtr AS amount_in_local_currency`), `stg_sap__ekbe.sql` (`dmbtr AS amount_local_currency`) — glossary key **`amount`** allows those aliases.

**Real steps:**

1. Open a PR that **touches** a file containing such a line (whitespace-only edits count if the file is in the diff), **or** add a **new** staging column using an approved alias on a field that maps to a flexible concept (e.g. `DMBTR` → `amount_local_currency`).
2. Ensure the line appears in the **git diff** vs base so the checker evaluates that column.

**Expect:** job **succeeds**; **`review.csv`** includes a row with reason **`flexible_alias`** for that output name.

---

## 3) Net-new column (no glossary entry) → CI **passes**, **`review.csv`** with reason (real)

**When it happens:** Someone adds an output that does not match any glossary concept (by source field or by name), e.g. new SAP field staged with a new alias not yet in `columns.yml`.

**Real steps:**

1. In any `models/edw/staging/sap/stg_sap__*.sql`, add a column from a field **not** covered in `columns.yml` for that concept, **or** a derived output with no matching entry.
2. Example pattern: bare rename of an obscure field → **`not_in_glossary_rename`**; single-field cleaning → **`not_in_glossary_cleaning`**; expressions like `CASE`/literals → **`not_in_glossary_derived`**.

**Expect:** job **succeeds**; **`review.csv`** lists the column with the matching **`not_in_glossary_*`** reason.

---

## 4) Removed column → **`removed.csv`** (real)

**When it happens:** A PR **deletes** an output column from the final `renamed` / `renamed_columns` CTE compared to the base branch.

**Real steps:**

1. On a branch, remove one `... AS output_name` line (and fix commas) from a real `stg_sap__*.sql` that exists on `main`.
2. Open the PR.

**Expect:** job **succeeds**; **`removed.csv`** lists the **removed** output alias (informational).

---

## 5) Exception → column **absent** from all CSV outputs (real)

**When it happens:** Data governance approves a **single** `(model, output_column)` override in `docs/exceptions/sap.yml`.

**Real steps:**

1. Add or keep an `exceptions` row: `model`, `column`, `reason`, `approved_by`, `approved_date` (ISO string).
2. In **that** model only, use the non-standard output name matching `column`.
3. PR touches the model and/or `docs/exceptions/sap.yml`.

**Expect:** that pair is **not** listed in `failures.csv`, `review.csv`, or `removed.csv`.

If you later **rename/remove** that output in SQL but **forget** to delete the exception row, **`exception_warnings.csv`** lists it (PR comment + stderr) so you can clean up `docs/exceptions/sap.yml` — still **does not** fail the job.

---

## 6) Sticky PR comment updates on every push (real)

**Steps:** Open a PR that runs `sap-column-naming` (any included path change). Push a **second** commit to the **same** PR (e.g. tweak a comment in a tracked SAP model or glossary file).

**Expect:** one bot comment (header `sap-column-naming`) **updates** to the latest `pr_comment.md` summary—no duplicate spam from that action.

---

## 7) Glossary-only PR still runs the workflow (real)

**Steps:** Open a PR that **only** changes files under **`docs/glossaries/sap/`** (e.g. `columns.yml`, this doc, README).

**Expect:** `sap-column-naming` runs, `dbt compile` for all SAP staging models, and the script **re-checks every** `stg_sap__*.sql` model against the updated glossary (no SAP `.sql` in the diff still triggers full model scan by design).

---

## Local check (same script as CI)

```bash
dbt compile --select path:models/edw/staging/sap
python .github/workflows/scripts/check_sap_column_naming.py models/edw/staging/sap/stg_sap__vbak.sql
```

Automated fixtures (not a substitute for real PRs): `python3 -m pytest tests/test_sap_column_naming.py -q`.

---

## After you are done validating

1. **Revert** throwaway PRs (failed rename experiments, temporary columns).
2. **Remove** demo-only `exceptions` rows and any scratch staging columns you added for testing.
3. Land a **single clean commit** with production CI + glossary only.
