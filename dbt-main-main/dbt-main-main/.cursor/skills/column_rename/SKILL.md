---
name: column-rename
description: >-
  Renames a column and propagates the change through downstream dbt lineage -
  SQL aliases, sibling yml column entries, doc blocks, and control/audit
  reports. Not for business-logic changes. Use when renaming a column in any
  staging, intermediate, or mart model.
disable-model-invocation: true
---

# Column rename

Also apply sections A, B, and D from [../pr_review/standards.md](../pr_review/standards.md) (YAML/files, naming and documentation, grain/keys/tests).

## Inputs required

Ask the user for these before starting if not provided:

- **Source model** - path or `ref()` name
- **Old column name**
- **New column name**

Example invocation:

```
Rename currency_type to purchase_currency_type in int_purchase_order__expand_line_items
```

## Workflow

1. **Scope** - Confirm the old column exists in the source model SELECT. Grep all `ref()` consumers across intermediate, mart, and audit/control layers. Skip unrelated models that happen to have the same column name. If more than 3 files will change, or if the rename is schema-breaking or causes architectural changes, confirm with the user before proceeding.
2. **SQL** - Rename at the source model first, then update each downstream model: SELECT aliases, GROUP BY, JOIN conditions, `dbt_utils.star` except lists. No bare `SELECT *` introduced in EDW layers.
3. **YAML** - Update the column entry in each affected sibling `_<model>.yml`. Rename only; do not add or remove columns.
4. **Doc blocks** - If the doc block is used only within this lineage, rename it. If it is shared across unrelated models, split it into a new block and leave the original intact. Update all `{{ doc("...") }}` references to match.
5. **Control reports (`ctrl_*`)** - The legacy `old_*` block keeps original source column names. In the new `new_*` block, alias the renamed column back to the comparison name for `audit_helper.compare_queries`:
   ```sql
   COALESCE(purchase_currency_type, '') AS currency_type,
   ```
   Apply the same to any `diag_ctrl_*` companions if present.
6. **Verify** - Grep the old column name; only intentional leftovers (control report aliases, doc block history comments) should remain. Grep for stale `doc("old_name")` references. Confirm yml column lists match SQL output.
7. **Do not commit** unless the user explicitly asks.

## Checklist

- [ ] Old column confirmed in source SELECT before starting
- [ ] All `ref()` consumers in lineage updated; unrelated models untouched
- [ ] YAML column entries updated across all affected models
- [ ] Doc blocks renamed or split; all `{{ doc("...") }}` references updated
- [ ] Control reports alias new name back to comparison name
- [ ] No redundant tests introduced; no file renames or deletes without user approval
- [ ] Grep for old name returns only intentional leftovers

## Output format

```
## Summary of changes
<table: file | change type | detail>

## Lineage impacted
<list of models updated>

## Intentionally not changed
<models skipped and why>

## Functional impact
<logic changes, breaking consumers, audit scope, rebuild required>
```
