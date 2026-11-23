<!-- Inspired by MADR: https://github.com/adr/madr/blob/4.0.0/template/adr-template.md?plain=1 -->

# ADR-0003: Build `fact_exchange_rate` as a Gap-Filled Union of Legacy EDW and SAP TCURR, with SAP Precedence

**Date:** 2026-06-22
**Status:** Accepted
**Type:** Technology
**Stakeholders:** Data Engineering, BI (PowerBI)

---

## Context

J.Crew reports monetary measures in USD, but transactions are recorded in local currency (CAD, EUR, GBP, HKD). A single daily-rate table is needed as the shared FX dependency for all USD conversions (see ADR-0002, which assigns the conversion itself to the semantic layer). That table must give every consuming query a usable rate for any calendar date, including weekends, holidays, and dates the source never published.

Two sources of truth exist:

- **Legacy** `EDW.analytics.t_exchange_rate` (BW), staged one-time as `stg_edw__t_exchange_rate` — historical rates predating the SAP feed.
- **New** SAP `TCURR`, staged as `stg_sap__tcurr` — the ongoing daily feed.

This was built and refined across several merges: SAP rates introduced in DA-3330 (#418); renamed/aligned to EDW standards in DA-3444 (#427, `pk`→`exchange_rate_key`, `fact_` prefix, `source`→`source_system`); unit tests added for both refresh modes; and the gap-fill made mode-independent in #483 after a full refresh was found to drop forward-carried rows and reopen coverage holes (surfacing downstream as silent NULL USD amounts).

The legacy source is intended to be retired: `stg_edw__t_exchange_rate` is a one-time historical load that will be dropped once the new model has run successfully for an agreed validation period and parity is confirmed via the `ctrl_exchange_rate` audit.

## Considered Options

### Option A: Union legacy EDW + SAP TCURR, SAP-preferred, with full-coverage gap-fill

Full refresh unions both sources; incremental takes only changed SAP rows (watermarked on `last_synced_at`) and merges on `exchange_rate_key`. On a key collision, the SAP row wins (`QUALIFY ROW_NUMBER ... sap.prd.tcurr_v first`). Scope is filtered to `exchange_rate_type = 'M'` (Average Market Rate, the only type PBI uses), `target_currency = 'USD'`, and `source_currency IN ('CAD','EUR','GBP','HKD')`. Every calendar date from 2015-01-01 to today (from the DE-owned `ref_dates` spine) that has no explicit usable rate is forward-carried from the most recent known rate. `source_system` is stamped on every row for lineage/audit.

- Good, because it preserves pre-SAP history while moving the ongoing feed to SAP, giving one continuous series
- Good, because SAP precedence makes the authoritative source win deterministically when both publish the same key
- Good, because full-date coverage means downstream joins on `exchange_rate_date` never return NULL for a missing date
- Good, because `source_system` makes every row's origin auditable, which drives the legacy-vs-new parity check
- Bad, because gap-fill must run in both refresh modes (a mode-specific `gap_source`), which is non-obvious and was a latent bug until #483
- Bad, because the currency/rate-type scope is hard-coded; adding a currency or supporting type `P` requires a model change

### Option B: SAP TCURR only

Drop the legacy source entirely and build from `stg_sap__tcurr`.

- Good, because it is the simplest model with a single source
- Bad, because TCURR does not cover the full pre-SAP history, breaking historical USD reporting

### Option C: Legacy EDW only

Keep the BW-sourced historical table as the permanent source.

- Bad, because it is a frozen one-time load with no ongoing feed and would require manual maintenance forever

### Option D: No gap-fill — expose only explicitly published rate dates

- Good, because the table contains only source-published rates with no synthetic rows
- Bad, because every downstream conversion on a weekend, holiday, or missing date returns NULL USD, pushing gap handling into every consumer

## Decision

We will build `fact_exchange_rate` as a union of the legacy EDW historical rates and the SAP TCURR feed, with SAP taking precedence on key collisions, scoped to rate type `M` / target `USD` / source currencies `CAD, EUR, GBP, HKD`. Every calendar date is gap-filled by forward-carrying the most recent known rate, and this gap-fill runs on both full refresh and incremental. The model is incremental (`merge` on `exchange_rate_key`); the legacy source is unioned only on full refresh and will be retired after a validation period confirms parity.

Chosen option: **Option A**, because it is the only option that preserves historical continuity, moves the live feed to the authoritative SAP source, and guarantees gap-free date coverage for all downstream USD conversions.

## Receipts

- **Tickets:** DA-3330 (introduce SAP exchange rates, #418), DA-3444 (standardize naming/structure, #427)
- **PR:** #483 — gap-fill made mode-independent; spine moved to `ref_dates`; no-gap test added
- **Related:** ADR-0002 (FX conversion owned by the semantic layer)
- **No external communication** — modeling decisions made internally by Data Engineering with PBI sign-off on grain/scope

## Scope

- `models/edw/marts/edw/exchange_rate/fact_exchange_rate.sql` — union + SAP-preferred dedup + forward-carry gap-fill + incremental merge
- `exchange_rate_key` — surrogate key = hash(`exchange_rate_type`, `exchange_rate_date`, `source_currency`, `target_currency`)
- `source_system` — lineage stamp (`sap.prd.tcurr_v`, `edw.analytics.t_exchange_rate`, `dbt_model_exchange_rate`)
- Scope filter — `exchange_rate_type = 'M'`, `target_currency = 'USD'`, `source_currency IN ('CAD','EUR','GBP','HKD')`
- `models/edw/staging/edw/stg_edw__t_exchange_rate.sql` — one-time historical load, slated for retirement
- `models/edw/audits/ctrl_exchange_rate.sql` — legacy-vs-new parity audit
- `tests/edw/assert_fact_exchange_rate_no_date_gaps.sql` — no multi-day coverage gaps per currency pair

## Validation (before retiring the legacy source)

As agreed, the migration runs as a **one-time full reload that retains all historical exchange-rate data** from the legacy source. From a defined **cutoff date** forward, the legacy union is no longer needed and ongoing maintenance is handled by the **incremental forward-fill logic** (new SAP rows merged on `exchange_rate_key`, plus daily gap-fill that forward-carries the most recent rate). In short: full reload to seed history → cutoff → incremental forward-fill from then on.

The legacy `T_` source is dropped only after the new model has run successfully for an agreed validation window (should be agrred with BI Team). The window confirms the model is correct in production, not just in unit tests:

1. **Full reload retains history:** the initial full refresh loads and preserves the complete legacy series (back to 2015-01-01); row counts and date coverage per currency pair match the legacy source for the pre-cutoff range.
2. **Parity (primary gate):** `ctrl_exchange_rate` (audit-helper `compare_queries`) must show 100% of rows with `in_a = TRUE AND in_b = TRUE` for `exchange_rate_date >= '2015-01-01'` — legacy and new agree on every type/date/currency-pair key.
3. **Cutoff handover to incremental:** after the cutoff date, confirm new rates arrive only via the incremental SAP path (no further dependence on the legacy union) and that incremental runs preserve the pre-cutoff history untouched.
4. **No coverage gaps:** `assert_fact_exchange_rate_no_date_gaps` returns zero rows after both a full refresh and subsequent incrementals — confirms forward-carry holds across mode transitions (the failure mode fixed in #483).
5. **Both refresh modes:** run at least one full refresh and several incrementals during the window; confirm the full refresh does not drop `source_system = 'dbt_model_exchange_rate'` rows.
6. **SAP precedence:** spot-check keys present in both sources resolve to the SAP value with `source_system = 'sap.prd.tcurr_v'`.
7. **Key integrity:** `unique` / `not_null` on `exchange_rate_key` and `not_null` on `exchange_rate` pass on every run.

**Exit criterion:** when steps 1–7 hold across the full window, retire `stg_edw__t_exchange_rate` and `EDW.analytics.t_exchange_rate` and remove the full-refresh-only legacy union from the model — leaving incremental forward-fill as the steady-state. If any step fails, fix and restart the window.

## Consequences

- `fact_exchange_rate` is the single shared FX dependency for all USD conversions; coverage or quality issues here surface across every consuming report — the gap-fill, the no-gap test, and `ctrl_exchange_rate` are the primary safeguards
- Gap-fill is intentionally mode-aware (`{{ this }}` on incremental, `exchange_rate_final` on full refresh); future edits must preserve gap-fill in both modes or coverage holes silently reopen
- After the cutoff and validation window, steady-state is incremental forward-fill only; the full reload is a one-time seeding step and the legacy union/`T_` staging are removed
- The currency and rate-type scope is hard-coded; supporting a new currency or rate type `P` is a deliberate model change plus a re-validation, not a config toggle
- Until retirement, both the legacy union (full-refresh) and the SAP incremental path must be kept in sync
- `source_system` lineage is a build-time contract relied on by both the dedup precedence and the audit; it must not be dropped
