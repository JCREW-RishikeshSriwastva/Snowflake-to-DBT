<!-- Inspired by MADR: https://github.com/adr/madr/blob/4.0.0/template/adr-template.md?plain=1 -->

# ADR-0002: Store Local Currency on Transactional Facts; Apply FX Conversion in the Semantic Layer

**Date:** 2026-06-18
**Status:** Accepted
**Type:** Conceptual
**Stakeholders:** Data Engineering, BI

---

## Context

Some transactional fact tables record monetary measures (e.g. sale amounts, taxes, discounts) in the currency of the market where the transaction occurred. J.Crew operates across multiple markets — USD, CAD, GBP, EUR — meaning a single fact table may carry rows denominated in different currencies.

Downstream reporting frequently requires amounts expressed in a single reporting currency (USD). A decision was needed on where and how that conversion should happen: inside the warehouse fact model at build time, or at consumption time in the semantic/metric layer.

`fact_retail_sales_receipts` is the first transactional fact model to surface this problem, but the same pattern will apply to any future fact table whose source records monetary values in local currency.

A supporting infrastructure model, `fact_exchange_rate`, already exists. It provides daily exchange rates per currency pair, is gap-filled so that every calendar date has a rate, and is joinable via `exchange_rate_date` and `source_currency`.

## Considered Options

### Option A: Store local currency on the fact; expose join columns; let the semantic layer convert

The fact table stores all monetary measures in their original local currency. Two columns are added to support a join to `fact_exchange_rate`: the transaction date (to match `exchange_rate_date`) and the ISO currency code (to match `source_currency`). No USD-converted metric is materialized in the warehouse. The BI team owns the conversion logic in the semantic/metric layer.

- Good, because metric semantics — which rate to apply, whether to use spot or average, and what stability guarantees the business requires — are business definition problems, and those definitions belong in the semantic layer where the BI team can own and evolve them
- Good, because there is only one place where USD amounts are produced, eliminating the risk of the same metric being calculated with different FX treatments in different systems
- Good, because the fact table stays faithful to source: it records what happened, not a derived interpretation of what happened
- Bad, because USD conversion requires a runtime join in every downstream query; if `fact_retail_sales_receipts` is large, that join has performance implications that must be managed in the semantic layer or via BI tooling materialization

### Option B: Calculate USD metric at build time on the fact; stamp the rate used

At build time, the fact model joins to `fact_exchange_rate`, multiplies local-currency measures by the applicable exchange rate, and materializes both the local-currency and USD-converted columns. The `exchange_rate` value used is stamped on the row for auditability.

- Good, because USD amounts are pre-computed and require no join at query time
- Good, because the rate used for each row is auditable — a consumer can see exactly what rate was applied to a given transaction
- Bad, because the FX conversion methodology is baked into the warehouse model: if the business decides a different rate type, rate date, or averaging window should be used, a full pipeline restatement is required
- Bad, because the DE team would be making a metric definition decision (which rate to use) that is properly owned by the BI team
- Bad, because if the semantic layer also performs conversions for any reason, the same metric exists with two different treatments, creating a governance problem

## Decision

We will store monetary measures on transactional fact tables in their original local currency. Each transactional fact table with local-currency measures will expose the columns required to join to `fact_exchange_rate` — at minimum, a transaction date column and an ISO currency code column. USD conversion will not be calculated in the warehouse. That calculation is owned by the BI team and performed in the semantic/metric layer.

Chosen option: **Option A**, because FX conversion methodology is a metric definition problem owned by the BI team, and the semantic layer is the correct place to apply and govern that definition.

## Receipts

- **No business communication** — decision made internally between Data Engineering (Erik Ferguson) and BI (Tim Chodaczek, Amanda Yan) on 2026-06-18

## Scope

This decision governs all transactional fact tables in the EDW layer that record monetary measures in local currency.

- `fact_retail_sales_receipts` — first model subject to this pattern; must expose `transaction_date` and `currency_code` to support a join to `fact_exchange_rate`
- Any future transactional fact table whose source records amounts in local currency is subject to the same treatment

## Consequences

- All transactional fact tables with local-currency measures must include a `currency_code` and a joinable date column as a build-time requirement — these are non-negotiable columns for any model in this category
- The BI team is responsible for implementing and governing the `fact_exchange_rate` join in the semantic layer, including the choice of rate type and any rate-stability guarantees required by the business
- USD amounts will not be available directly from the fact table; any consumer who bypasses the semantic layer and queries the fact directly will only see local-currency values
- Pre-computation performance gains from Option B are foregone; if query performance against large fact tables becomes a problem, the mitigation path is materialization within the BI tooling rather than pushing conversion logic into the warehouse
- `fact_exchange_rate` is a shared dependency for all conversions; coverage gaps or rate quality issues in that model will surface as NULL or incorrect USD amounts across all consuming reports — the gap-fill logic and data tests on `fact_exchange_rate` are the primary safeguard against this
