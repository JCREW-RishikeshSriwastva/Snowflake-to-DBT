---
name: pr-review
description: >-
  Runs a full dbt PR review against main using team DE standards. Checks
  sql/yml parity, grain, naming, staging rules, tests, sources, and layer
  hygiene. Returns findings grouped as Blocking / Should fix / Minor / Design
  questions (for human reviewer). Use when reviewing a branch, PR, or dbt
  changes before merge. Also supports scoped reviews: staging sql only,
  model yml only, source yml only, or dbt_project.yml only.
disable-model-invocation: true
---

# dbt PR review

Full DE standards live in [standards.md](standards.md). Read that file in full before producing findings.

## Workflow

1. Confirm the base branch (default `main`) and current branch.
2. Run:
   ```
   git log main...HEAD --oneline
   git diff main...HEAD --stat
   git diff main...HEAD
   ```
3. Read the PR description if the user or `gh pr view` provides one.
4. Read every changed `.sql`, `.yml`, and `dbt_project.yml` file in the diff.
5. Open and read [standards.md](standards.md) fully.
6. Apply sections A-K to all changed files.
7. For each changed file type, also apply the matching focus checklist from `standards.md`:
   - Staging `.sql` - staging SQL checklist and model yml checklist
   - `_<model>.yml` - model yml checklist
   - `_src_*.yml` - source yml checklist
   - `dbt_project.yml` - dbt_project checklist
8. Where renames or grain changes exist, grep downstream `ref()` consumers for lineage impact.
9. Return the review using the output format below. Do not commit unless asked.

## Output format

Use exactly these headings, in this order:

```
## Verdict
Approve | Request changes | Needs discussion

## Scope
<files changed, intent summary>

## PR description vs code
<table: claim vs code reality>

## Blocking
<numbered list - each item: issue + file path>

## Should fix
<numbered list>

## Minor / polish
<numbered list>

## Design questions (for human reviewer)
<grain choice, fact vs dim, SCD type, metric definition, cross-team alignment,
non-standard SAP renames without justification - not blocking unless clearly wrong>

## What looks good
<bullets>
```

## Severity

- **Blocking** - compile/parse failure, missing yml, grain mismatch, yaml/sql drift that breaks docs or tests, misleading renames, deleted rows not filtered, `ref()`/`source()` violations, CI test failure.
- **Should fix** - convention violations, missing tests, redundant config, weak descriptions, aggregation or filter concerns in staging without documented justification.
- **Minor** - typos, dead code, comment duplication, SQL style-only nits (e.g. `End` vs `END`, redundant alias `order_type AS order_type`).
- **Design questions** - human judgment calls; do not mark Blocking unless implementation is clearly wrong for the stated use case.

## Rules

- For column renames across lineage use `.cursor/ai_prompts/column_rename.md` instead of this skill.
- Scoped reviews (one file type only): apply the relevant focus checklist from `standards.md` plus sections A-K.
- Do not invent alternate checklists; all standards are in `standards.md`.
