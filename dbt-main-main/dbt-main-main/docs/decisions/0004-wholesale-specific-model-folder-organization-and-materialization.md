<!-- Inspired by MADR: https://github.com/adr/madr/blob/4.0.0/template/adr-template.md?plain=1 -->

# ADR-0004: Isolate Wholesale-Specific Logic into Dedicated Folders and Schemas

**Date:** 2026-07-08
**Status:** Accepted
**Type:** Conceptual
**Stakeholders:** Data Engineering (Erik Ferguson), Wholesale Reporting (Praveen)

---

## Context

Wholesale is a distinct sales channel with its own business logic (e.g. delivery-header dates, wholesale-specific attribution) layered on top of shared SAP and EDW concepts. As wholesale modeling work ramps up, new intermediate and mart models are being built that mix wholesale-only logic into the generic `edw/intermediate/edw` and `edw/marts/edw` folders.

This creates two risks:

- **Logic bleed:** Generic EDW models accumulate channel-specific business rules that only apply to wholesale, making them harder to reason about and reuse for other channels.
- **Duplicate logic:** Without a clear rule for where new logic belongs, wholesale-specific concepts get rebuilt in multiple places instead of reused, and vice versa — generic concepts get needlessly forked into wholesale-only copies.

A decision was needed on where wholesale-specific models physically live in the project, how to consistently decide whether new logic is "generic EDW" vs. "wholesale-only," and where those models materialize in Snowflake.

## Considered Options

### Option A: Dedicated wholesale folders, decided via a duplication/append/genericity decision tree

Introduce `models/edw/intermediate/wholesale` and `models/edw/marts/wholesale` as the default home for any new wholesale-specific model. Only build net-new logic in the generic `edw/intermediate/edw` folder if it can be proven to be generic across business processes. Anything with doubt defaults to the wholesale-specific folder.

- Good, because it gives a repeatable, low-ambiguity rule for a decision that otherwise depends on case-by-case judgment calls
- Good, because it biases toward isolation by default ("doubt → wholesale"), which limits the blast radius of channel-specific logic on shared EDW models
- Good, because it explicitly directs developers to check for existing/reusable logic first, reducing duplicate-logic risk
- Good, because wholesale ownership, testing, and materialization can be reasoned about and governed independently of the generic EDW layer
- Bad, because genuinely generic logic that is initially misjudged as wholesale-specific may need to be moved into `edw/intermediate/edw` later, which is a breaking change for downstream references
- Bad, because it adds an additional folder/schema pair to maintain and document

### Option B: Keep all EDW logic in the existing `edw/intermediate/edw` and `edw/marts/edw` structure; tag wholesale models instead of relocating them

Continue building all EDW logic — wholesale or otherwise — in the existing generic folders, and use dbt tags/groups to mark which models are wholesale-specific.

- Good, because it avoids folder churn and keeps a single intermediate/marts structure
- Bad, because it gives no structural signal to developers about where wholesale-only logic should or shouldn't be reused, so the "is this generic?" judgment call has to be re-made every time with no default answer
- Bad, because tags are opt-in metadata, not physical isolation — nothing prevents wholesale-only logic from silently being built directly into a model that other channels depend on

## Decision

We will create dedicated folders for wholesale-specific models — `models/edw/intermediate/wholesale` and `models/edw/marts/wholesale` — and materialize them at `PROD_INTERMEDIATE.WHOLESALE` and `PROD_DATASTORE.WHOLESALE` respectively. New wholesale logic defaults to these folders unless it can be shown to be generic and reusable, in which case it belongs in `edw/intermediate/edw`; that placement is the exception, not the norm.


Before building any new model or logic, a developer works through this decision tree in order:

1. **Does this logic already exist elsewhere in dbt?** If so, reuse the existing model/logic instead of rebuilding it.
2. **Is this appending to or transforming an existing model?** If appending net-new attributes to an existing model's grain, add the columns to that existing model. If transforming/re-deriving what the model already does, break the transformation out into a wholesale-specific model instead of modifying the shared model's original behavior.
3. **Is this genuinely new logic not present anywhere in dbt?** If it can be proven generic to all business processes (not just wholesale), build it in `edw/intermediate/edw`. If there is any doubt about generality, isolate it in `edw/intermediate/wholesale`.
4. **Everything else** — logic that is new and specific to wholesale — goes into the wholesale-specific folder.

Chosen option: **Option A**, because a structural default with an explicit decision tree removes ambiguity from a recurring judgment call and physically limits the blast radius of channel-specific logic on shared EDW models, at an acceptable cost of occasionally having to relocate a model that turns out to be more generic than first assumed.

### Worked examples

| Scenario | Decision tree step | Outcome |
|---|---|---|
| Exploding prepacks into components | Step 1 — logic already exists | Reuse `int_product__explode_prepack_components` |
| Looking up EAN Type for a `material_id` | Step 2 — appending an attribute lookup to an existing model's grain | Append to `dim_product` |
| Linking order headers to order lines; all sales types need this | Step 3 — new logic, provably generic across business processes | Build in `edw/intermediate/edw/sales` |
| Linking a sales line to a delivery header date; unclear if regular sales use this | Step 3 — new logic, generality unproven / in doubt | Build in `edw/intermediate/wholesale` |

## Receipts

- **No external communication** — decision made internally by Erik Ferguson via Teams question

## Scope

This decision governs the EDW intermediate and marts layers for all wholesale-related modeling work.

- `models/edw/intermediate/wholesale` — new wholesale-specific intermediate models; materializes to `PROD_INTERMEDIATE.WHOLESALE`
- `models/edw/marts/wholesale` — new wholesale-specific mart models; materializes to `PROD_DATASTORE.WHOLESALE`
- `models/edw/intermediate/edw` — the shared/generic intermediate folder; remains the exception path for wholesale-adjacent work, reserved for logic proven generic across business processes
- Any existing shared EDW model (e.g. `dim_product`) that receives appended, non-wholesale-specific attribute lookups on behalf of wholesale use cases

## Consequences

- All new wholesale-specific intermediate and mart models are created under `models/edw/intermediate/wholesale` and `models/edw/marts/wholesale`, giving wholesale logic a single, predictable home and a schema boundary in Snowflake (`PROD_INTERMEDIATE.WHOLESALE`, `PROD_DATASTORE.WHOLESALE`) that can be governed and tested independently of shared EDW models
- `models/edw/intermediate/edw` stays reserved for logic that is demonstrably generic; any developer proposing to add wholesale-motivated logic there should expect to justify genericity in PR review — this is the intended friction point that keeps the generic layer clean
- The decision tree requires developers to search for existing/reusable logic first, which reduces the risk of duplicate implementations across channels, but depends on developers actually doing that search — it is a process control, not an automated one
- Logic that is misjudged as wholesale-specific but later proven generic (or vice versa) will need to be relocated between folders/schemas; this is an accepted, occasional cost of biasing toward isolation by default
- This pattern establishes the template for any future channel- or subject-specific folder (e.g. a hypothetical `models/edw/intermediate/retail` or `wholesale`-equivalent for another business line) — the same decision tree should be reused rather than re-litigated
