# Architecture Decision Records

This folder contains Architecture Decision Records (ADRs) for the `dbt-main` data platform. ADRs are the written record of *why* the system is built the way it is — not what it does, but what was decided and what authorized the decision. They exist so future developers don't reverse intentional choices, and so the data platform can be audited against its own stated requirements.

For architectural guidelines that inform these decisions, see [Confluence for the link to the most recent version](https://confluence.jcrew.com/spaces/DE/pages/827195417/MDH+Process+Outputs).

---

## Contents

- [When to write an ADR](#when-to-write-an-adr)
- [How to write an ADR](#how-to-write-an-adr)
- [Storing receipts in Confluence](#storing-receipts-in-confluence)
- [How to link from dbt](#how-to-link-from-dbt)
- [What makes a good decision](#what-makes-a-good-decision)
- [Lifecycle](#lifecycle)

---

## When to write an ADR

Write an ADR when *any* of the following are true:

- A future developer could reasonably reverse or "fix" the logic without realizing it was intentional
- The decision came from a stakeholder communication, business requirement, or approval — there is a receipt
- An alternative was explicitly rejected, even informally
- The decision has a non-obvious trade-off or known consequence

**The litmus test:** *"Would I need to explain this in a PR review to avoid a change request?"* If yes, write an ADR.

The following do **not** need an ADR:

- Pure technical housekeeping: renaming a model, fixing a typo, adding a test
- Decisions that are self-evident from the code and have no business context behind them

### Inherited decisions

If a model is a direct conversion of a predecessor system (e.g., a SAP report or control report), it inherits all decisions previously made for that report. Those decisions do not need to be retroactively documented — the existence of the predecessor artifact is sufficient lineage. Only decisions that **diverge from or extend** the predecessor require an ADR.

---

## How to write an ADR

1. Copy `_template.md` into this folder
2. Assign the next available number by scanning existing files and incrementing
3. Name the file `XXXX-short-slug.md` using a kebab-case summary of the decision
   - Example: `0001-is-comp-flag-accepts-ct-comp-flag-stored.md`
4. Fill in `Type` and `Scope` first — they force the right level of thinking before prose
5. One decision per ADR. If you are debating whether to split, split.
6. Status defaults to `Accepted`. Use `Superseded by ADR-XXXX` or `Deprecated` only when a decision is replaced or retired.
7. Title is imperative and outcome-focused
   - Good: *"Accept CT_COMP_FLAG_STORED as a comp flag value"*
   - Bad: *"Comp flag discussion"*

### Decision types

| Type | Description | Scope examples |
|---|---|---|
| **Executive** | Platform, tooling, and paradigm choices | "Entire data platform", "EDW layer" |
| **Conceptual** | Modeling patterns and design standards | "All fact tables", "All staging models" |
| **Technology** | Implementation strategy and tool usage | Specific dbt models |
| **Implementation** | Business logic and source-level decisions | Specific models and columns |

---

## Storing receipts in Confluence

Raw artifacts — screenshots, email pastes, Slack exports, attached files — live in Confluence, not in git. Create one page per ADR under:

> **Confluence Space [https://confluence.jcrew.com/spaces/DE/pages/846987457/Architecture+Decision+Records]**

Each Confluence receipt page must:

- **Include the ADR number in the page title** — e.g., `ADR-0001 — is_comp_flag source values`. This makes it searchable by ADR number directly in Confluence.
- Capture the artifact in full: paste the email body, embed the screenshot, attach the file
- Record the date, parties involved, and a one-line summary of what the artifact confirms
- Include a link back to the ADR file in this repo

The ADR's **Receipts** section then links to this page with a one-line description of what the artifact is. A reader should understand the nature of the receipt without needing to open the link.

### Receipt requirements

- A Confluence page link is sufficient on its own
- A ticket number (Linear/Jira) is sufficient on its own
- If neither exists, document the internal decision inline:
  > `No external communication — decision made internally by [names] on [date]`

---

## How to link from dbt

Reference the ADR in the YAML file at the model or column where the decision is **expressed in code** — not where data flows through passively.

### Column-level decision

Use when the decision governs a specific derived column or business rule:

```yaml
columns:
  - name: is_comp_flag
    description: "TRUE when the store is designated as a comp store for the period."
    meta:
      decision_records:
        - ADR-0001
```

### Model-level decision

Use when the decision governs the model as a whole (source selection, grain, materialization):

```yaml
models:
  - name: int_store__hyperion_store_comp_pivoted
    description: "Pivoted store comp data from Hyperion."
    meta:
      decision_records:
        - ADR-0002
```

### Scope guidance by type

| Type | Where to reference |
|---|---|
| Executive / Conceptual | Model-level `meta` on the most foundational affected model, or omit if the decision predates any specific model |
| Technology | Model-level `meta` |
| Implementation | Column-level `meta` when governing a specific column; model-level otherwise |

### SQL comments

Do **not** add a SQL comment unless the logic is particularly confusing and the YAML description alone would leave a developer guessing. The YAML is the primary documentation surface. When a comment is warranted, one line is enough:

```sql
-- See ADR-0001: CT_COMP_FLAG_STORED is treated as comp per business sign-off
```

### Downstream models

Downstream models do not repeat the reference. If a developer is tracing a column, they follow lineage upstream to the model where the logic and ADR reference live.

---

## What makes a good decision

Read this section before writing an ADR. A well-formed ADR documents a well-made decision. The following criteria should be satisfied before a decision is considered final.

### Strategic

The decision considers long-term impact on operations, maintenance, and system complexity. It conforms with the architectural principles in `docs/architecture_guidelines.md`:

- Does it make the user experience better or clearer?
- Does it give us flexibility and reusability?
- Can it be governed cleanly — is ownership and cost clear?
- Is it AI-friendly?

Prefer decisions that reduce the mental complexity of the overall system, not ones that optimize for the immediate task at the expense of coherence.

### Achievable and realistic

Follows a "good enough" philosophy. The decision neither under-engineers (creating future fragility) nor over-engineers (adding unnecessary complexity). A solution that works correctly and is maintainable by the team is better than an elegant solution that adds cognitive overhead.

### Based on requirements

Grounded in stated constraints: business domain knowledge, cost, technical limitations, and what is actually known at the time. Decisions made on undocumented assumptions are risks, not decisions. The Receipts section is where those constraints are anchored.

### Timeless

The decision should not become outdated quickly. This creates a bias toward established, well-understood paradigms over novel approaches. If a newer approach is chosen, the ADR should explicitly justify why the established alternative was insufficient.

---

## Lifecycle

| Status | Meaning |
|---|---|
| `Accepted` | The decision is current and in force |
| `Superseded by ADR-XXXX` | A newer decision has replaced this one |
| `Deprecated` | The decision no longer applies and nothing replaced it |

### To supersede an ADR

1. Write a new ADR documenting the replacement decision
2. Set the old ADR's status to `Superseded by ADR-XXXX`
3. Update `meta.decision_records` in all affected YAML files to reference the new ADR number

### To deprecate an ADR

1. Set status to `Deprecated`
2. Add a note in the Consequences section explaining why it no longer applies

**Never delete an ADR.** Superseded and deprecated records are part of the history of the system.
