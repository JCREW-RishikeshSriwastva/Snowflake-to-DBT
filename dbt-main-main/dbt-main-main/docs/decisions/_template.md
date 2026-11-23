<!-- Inspired by MADR: https://github.com/adr/madr/blob/4.0.0/template/adr-template.md?plain=1 -->

# ADR-XXXX: [Short imperative title — what was decided, not why]

**Date:** YYYY-MM-DD
**Status:** Accepted | Superseded by ADR-XXXX | Deprecated
**Type:** Executive | Conceptual | Technology | Implementation
**Stakeholders:** [Names or roles who were party to this decision]

---

## Context

[What situation or question forced a decision to be made?
Be factual and neutral — describe the problem, not the solution.
Include any constraints (technical, business, timeline) that were in play.]

## Considered Options

[List every option that was evaluated before landing on the decision.
If only one option was ever on the table, note that explicitly.]

### Option A: [Name]

- Good, because [argument]
- Good, because [argument]
- Bad, because [argument]

### Option B: [Name]

- Good, because [argument]
- Bad, because [argument]
- Bad, because [argument]

## Decision

[State the decision clearly in one or two sentences.
Start with "We will..." or "We decided to..."
Do not justify here — that belongs in Context and Consequences.]

Chosen option: **Option X**, because [one sentence justification].

## Receipts

[Links to the communications, approvals, or requirements that authorized this decision.
A Confluence page link or a ticket number is sufficient on its own.
If neither exists, document the internal decision inline.]

- **Confluence:** [ADR-XXXX — Page title](URL)
- **Ticket:** [LINEAR-XXXX or JIRA-XXXX](URL)
- **No external communication** — decision made internally by [names] on [date]

## Scope

[What does this decision govern? Varies by type:]
<!-- Executive:       "Entire data platform" or a specific platform area -->
<!-- Conceptual:      "All fact tables" / "All staging models" / "EDW layer" -->
<!-- Technology:      List specific dbt models -->
<!-- Implementation:  List specific dbt models and columns where the decision is expressed -->

- `model_name` — [column or aspect the decision governs]

## Consequences

[What becomes true as a result of this decision?
Include both positive outcomes and known trade-offs or risks.
If this supersedes a previous decision, note what changes.]
