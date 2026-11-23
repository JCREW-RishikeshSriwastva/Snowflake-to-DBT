<!-- Inspired by MADR: https://github.com/adr/madr/blob/4.0.0/template/adr-template.md?plain=1 -->

# ADR-0001: Accept CT_COMP_FLAG_STORED as a Valid Comp Flag Value

**Date:** 2026-05-18
**Status:** Accepted
**Type:** Implementation
**Stakeholders:** Data Engineering, Hyperion Team, PBI

---

## Context

Hyperion delivers store comp data as a single comma-delimited `POINT_OF_VIEW` string. Position 6 of that string carries the comp flag value. Historically, the only valid value at position 6 indicating a comp store was `CT_COMP_FLAG`.

In April 2026, the Hyperion team introduced a second value — `CT_COMP_FLAG_STORED` — without advance notice. This caused `is_comp_flag` to evaluate `FALSE` for all rows carrying the new value, silently dropping comp stores from downstream reporting.

A decision was required on whether to treat `CT_COMP_FLAG_STORED` as equivalent to `CT_COMP_FLAG`, reject it and require Hyperion to revert, or model it as a separate category.

## Decision

We will treat both `CT_COMP_FLAG` and `CT_COMP_FLAG_STORED` as valid values that map to `is_comp_flag = TRUE`. The raw value is retained in `flag_description` so any future divergence in meaning can be detected and modeled.

## Receipts

- **Ticket:** [DA-3895](https://linear.app/jcrew/issue/DA-3895)
- **Confluence:** [ADR-0001 — Accept CT_COMP_FLAG_STORED as a Valid Comp Flag Value](https://confluence.jcrew.com/spaces/DE/pages/846987461/ADR-0001)

## Scope

- `int_store__hyperion_store_comp_pivoted` — `is_comp_flag` CASE WHEN logic (lines 42–44)
- `int_store__hyperion_store_comp_pivoted` — `flag_description` exposed as audit column

## Consequences

- Comp store counts are accurate for any period where Hyperion delivers `CT_COMP_FLAG_STORED`
- A data test (`point_of_view_comp_flag_known_values` on `stg_hyperion__store_comp`) guards against unknown values appearing at position 6 — if Hyperion introduces a third variant, the test will fail before `is_comp_flag` silently drops stores again
- The singular test `assert_ct_comp_flag_in_latest_load` confirms at least one comp flag value is present in each load, catching a wholesale disappearance of both values
- We are dependent on the Hyperion team not introducing additional variants without communication; that risk is accepted and mitigated by the tests above
