<!-- Inspired by MADR: https://github.com/adr/madr/blob/4.0.0/template/adr-template.md?plain=1 -->

# ADR-0005: Select MAP Period as Current, then Earliest Future, then Latest Past

**Date:** 2026-07-21
**Status:** Accepted
**Type:** Implementation
**Stakeholders:** Julie Zucchi, Ashutosh Tripathi, Chirag Vira

---

## Context

The Zebra outbound product feed needs one set of MAP planning
attributes per style-color.

Source `t_map_attributes_period` stores multiple fiscal periods per
style-color. Period identifiers are fiscal year-quarter strings
(YYYYQ). The same style-color-period can also appear more than once
when multiple planning scenarios exist.

A single period must be chosen before those attributes can be attached
to the feed. When the current fiscal period is missing for a
style-color, the feed still needs a deterministic fallback.

A decision was needed to finalize which period to pick when we have multiple against a style-color.

## Considered Options

### Option A: Current -> latest past -> earliest future

- Good, because it prefers recent most historically known values when current is absent.
- Bad, because missing current can serve outdated MAP attributes instead
  of upcoming plan
- Bad, because Zebra consumers need forward-looking attributes when a
  style-color is not yet in the current quarter.
- Bad, because even after above priority selection, there may be case of duplciate records within the seletec period window.


### Option B: Current -> earliest future -> latest past

- Good, because the current fiscal period still wins when present
- Good, because missing current prefers the next planned period over
  stale past attributes.
- Good, because latest past remains available so attributes still exist
  when only history is present
- Bad, because even after above priority selection, there may be case of duplciate records within the seletec period window.

### Option C: Always use the maximum (latest) period only

- Good, because the rule is simple and deterministic
- Bad, because it can skip the true current period when future periods
  already exist in MAP
- Bad, because it does not express a business preference for current first and can also choose a far future period if available.

### Option D: Require current period only; null attributes when missing

- Good, because non-current attributes are never served
- Bad, because many style-colors lack a current-period row and would drop
  MAP fields from the Zebra feed. (87% didnt have current period at the time of writing this)

### Option E: Use MAX on metirc value;
- Bad, because it can give incorrect output and select an old value purely because of its name rather than if it's relevant to current date.

## Decision

Chosen option: **Option B**, because it prioritizes current plan, then
upcoming plan and only then historical attributes when current coverage
is incomplete.

- We will select one MAP period per style-color in this order: current
fiscal YYYYQ if present, else earliest future period, else latest past
period. 
- Current period is derived from `dim_retail_calendar` as
unpadded YYYYQ (`year_number` concatenated with `quarter_number`).
- At the selected period, attribute and rollout fields are collapsed with
`MAX` across scenario rows if there are still duplicates; 
- CF rollout values are retained instead of going back to find recent most non-CF value.



## Receipts

- **Confluence:** [ADR-0005 — Select MAP Period as Current, then
  Earliest Future, then Latest Past](https://confluence.jcrew.com/spaces/DE/pages/862947497/ADR-0005-map-period-selection-priority-decision)

## Scope

- `int_zebra_outbound__resolve_map_periods` —
  period selection priority
- `int_zebra_outbound__resolve_map_periods` —
  current period derivation from `dim_retail_calendar`
- `int_zebra_outbound__resolve_map_periods` —
  `MAX` collapse of attribute and rollout fields at the selected period

Downstream models (`int_zebra_outbound__join_product_attributes`,
`rpt_zebra__product`) inherit this decision via lineage and do not
repeat the ADR reference.

## Consequences

- Zebra product MAP attributes prefer current-quarter plan, then next
  planned quarter, then latest history
- Style-colors without a current-period row will show earliest future attributes
  when any future MAP row exists, even if past rows also exist
- Lexicographic compare on unpadded YYYYQ strings remains valid only
  while MAP and calendar share that format; format drift would break
  current matching and ordering
- Multi-scenario rows at the selected period are resolved by `MAX`
- If period priority must change again, supersede this ADR first rather than
  silently editing the selection order
