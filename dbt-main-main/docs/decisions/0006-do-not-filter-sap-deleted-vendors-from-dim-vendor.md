<!-- Inspired by MADR: https://github.com/adr/madr/blob/4.0.0/template/adr-template.md?plain=1 -->

# ADR-0006: Do Not Filter SAP-Deleted Vendors from dim_vendor

**Date:** 2026-08-10
**Status:** Accepted
**Type:** Implementation
**Stakeholders:** Data Engineering

---

## Context

`ctrl_fact_paxar_price` (the control report comparing legacy `EDW.ANALYTICS.T_PAXAR_PRICE` against the new `fact_paxar_price` mart) was failing on `vendor_name` mismatches. Investigation traced the root cause to `dim_vendor`, which filters out rows where SAP's `deletion_indicator` (LOEVM on LFA1) is `TRUE`.

`fact_paxar_price` joins to `dim_vendor` to enrich `vendor_name`. When a vendor referenced by a historical price-ticket push is later marked deleted in SAP master data (LFA1), that vendor disappears from `dim_vendor` entirely. The join then fails to find a match, `vendor_name` falls back to blank/null, and the row no longer reconciles against the legacy report — even though the legacy source (BW) never dropped the vendor from its own reference data.

The same filter is used as an `INNER JOIN` predicate in `bridge_vendor_product`, so a vendor being SAP-deleted also silently drops that vendor's purchasing-agreement rows from the bridge, with no signal to a consumer that rows are missing for this reason.

`deletion_indicator` is a soft, business-driven status flag set within SAP — distinct from `is_deleted`, the Fivetran-generated flag for rows physically removed at the source system level (which does need to be filtered, since those rows are no longer valid data at all).

## Considered Options

### Option A: Keep filtering deletion_indicator in dim_vendor; patch the join in fact_paxar_price only

Instead of changing `dim_vendor`, union in or separately look up deleted vendors only within `fact_paxar_price`.

- Good, because it's a smaller, localized change
- Bad, because it doesn't fix the same silent-drop problem in `bridge_vendor_product` or any other current/future consumer that joins to `dim_vendor`
- Bad, because it duplicates vendor-lookup logic outside the vendor dimension, which is exactly the kind of logic bleed the dimension exists to prevent

### Option B: Remove the deletion_indicator filter from dim_vendor and expose the column; let consumers filter downstream

Stop dropping SAP-deleted vendors at the dimension level. Expose `deletion_indicator` as a column on `dim_vendor` (and propagate it to `bridge_vendor_product`) so any consumer — including the BI/semantic layer — can decide whether to include or exclude deleted vendors.

- Good, because it fixes the root cause once, for every current and future consumer of `dim_vendor`, not just `fact_paxar_price`
- Good, because it matches how the legacy BW-based system behaved (vendor reference data was not silently dropped), restoring parity for control reports
- Good, because filtering is a presentation-layer decision (does this report want active vendors only?), not a fact that should be baked irreversibly into the dimension
- Bad, because any downstream query that assumed `dim_vendor` was "active vendors only" must now filter explicitly, or it will surface deleted vendors it did not previously see

## Decision

We will stop filtering SAP-deleted vendors (`deletion_indicator = TRUE`) out of `dim_vendor`. All vendors are retained regardless of deletion status, and `deletion_indicator` is exposed as a column so filtering can happen in the BI/semantic layer instead of being irreversibly applied at the dimension. `is_deleted` (Fivetran hard-delete) continues to be filtered, since those rows represent data no longer present at the source at all.

Chosen option: **Option B**, because it fixes the underlying join-miss problem for every current and future consumer of `dim_vendor`, restores parity with the legacy system's behavior, and moves the "should deleted vendors be visible?" decision to the layer where it can vary by report instead of hard-coding one answer into shared reference data.

## Receipts

- **No external communication** — decision made internally by Data Engineering following diagnostic investigation of the `ctrl_fact_paxar_price` control report failure on 2026-08-10

## Scope

- `dim_vendor` — removal of the `deletion_indicator = FALSE` filter; `deletion_indicator` exposed as a column
- `bridge_vendor_product` — `vendor_deletion_indicator` column added (sourced from `dim_vendor.deletion_indicator`); the join to `dim_vendor` is no longer implicitly filtered by vendor deletion status
- `snapshot__dim_vendor` — new snapshot created to retain history of `dim_vendor`, including transitions of `deletion_indicator`, since `dim_vendor` itself is SCD Type 1

## Consequences

- `fact_paxar_price` (and any other current/future model joining to `dim_vendor`) now resolves `vendor_name` and `vendor_key` correctly for vendors that were later marked deleted in SAP, fixing the `ctrl_fact_paxar_price` control report mismatch
- `bridge_vendor_product` no longer silently drops purchasing-agreement rows for vendors that are SAP-deleted; those rows now appear with `vendor_deletion_indicator = TRUE`, which is a visible behavior change for any existing consumer of that bridge
- Any BI/semantic-layer report that wants "active vendors only" must add an explicit filter on `deletion_indicator` (and, where applicable, `vendor_deletion_indicator`) — this is no longer handled for them by the dimension
- `dim_vendor` itself remains SCD Type 1 (no history), so `snapshot__dim_vendor` is required to answer "when was this vendor marked deleted / reinstated" — without it, a vendor's deletion history would be unrecoverable
- We are dependent on downstream teams updating any reports that implicitly relied on `dim_vendor` being "active vendors only"; that risk is accepted and mitigated by the column being clearly named and documented with a decision-record reference
