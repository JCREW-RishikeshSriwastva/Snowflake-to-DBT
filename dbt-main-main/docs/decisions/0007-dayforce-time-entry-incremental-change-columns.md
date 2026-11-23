<!-- Inspired by MADR: https://github.com/adr/madr/blob/4.0.0/template/adr-template.md?plain=1 -->

# ADR-0007: Limit Dayforce Time-Entry Incremental Updates to Punch Payload Columns

**Date:** 2026-09-21
**Status:** Accepted
**Type:** Implementation
**Stakeholders:** Erik Ferguson, Data Engineering

---

## Context

Dayforce punches arrive as a trailing 30-day rolling CSV (`Jcrew_TimeEntryExport_YYYYMMDD.csv`). The same punch is copied on about 30 successive files. `stg_dayforce__jcrew_timeentry` is an incremental merge: the watermark is the export date in the filename, `QUALIFY` keeps the latest file inside a batch, and a later run merges a `time_entry_key` only when selected payload columns differ from the stored row. Punches that age out of the window are not deleted.

The seven-column grain (`store_number`, `punch_start_date`, `punch_start_time`, `punch_end_date`, `punch_end_time`, `period_type`, `employee_number`) is the punch identity. A change there is a new key, not an update of the existing row.

Review of PR 518 asked which columns are allowed to mark an existing punch as changed, and whether other columns were tested for drift across file versions. Columns left off that list stay at the value from the first run that stored the key. That is a fault point: employee, org, position, schedule, and pay-setup attributes still sit on the punch row because those dimensions do not exist yet. A later export can revise them without the merge noticing.

`ctrl_fact_time_entry` compares some of those sticky columns (employee names, `schedule_hash`, `schedule_meal_hash`) against legacy `t_dayforce`. A drift that the merge ignores will not show up as a restaged value in that control report.

No column-by-column comparison of successive export files was run. The split is an architectural cut, not a measured drift result.

## Considered Options

### Option A: Merge when any staged column changes

Compare the full row (excluding load-audit columns) and upsert whenever any business column differs.

- Good, because a later file always replaces every attribute on an existing punch
- Bad, because rolling copies that differ only on stable attributes or file metadata rewrite the row and undo the incremental skip
- Bad, because it treats future dimension attributes as punch facts

### Option B: Merge only when punch-payload columns change

Update an existing key only when `punch_hash`, `net_hours`, `labour_metric_hours`, `pay_code_name`, or `punch_cross_reference` changes. Leave employee, org, position, schedule, and pay-setup columns at the first stored value until they move to dimensions.

- Good, because identical rolling copies are skipped
- Good, because the columns that can be corrected inside the 30-day window (punch identity hash, hours, pay code) still refresh
- Bad, because a later file that changes only a name, schedule hash, position, or pay group for the same key does not update staging
- Bad, because those attributes remain on the punch row until the dimensions exist, so the stale value is what downstream models and the control report see

### Option C: Drop the non-punch columns from staging now

Remove employee, org, position, schedule, and pay-setup columns from the punch model immediately.

- Good, because there is nothing left to go stale
- Bad, because the dimensions do not exist, and the `t_dayforce` control report still compares names and schedule hashes on the punch

## Decision

We will update an existing Dayforce time-entry key only when one of these columns changes: `punch_hash`, `net_hours`, `labour_metric_hours`, `pay_code_name`, `punch_cross_reference`. A new `time_entry_key` is always inserted.

Employee attributes (`employee_first_name`, `employee_last_name`, `hire_date`, `seniority_date`), org and position (`org_name`, `org_code_detail`, `position_*`, `is_non_service_position`), schedule linkage (`schedule_hash`, `schedule_meal_hash`), and pay setup (`pay_group`, `pay_group_reference`, `pay_type_name`, `pay_type_reference`, `pay_period_start_date`, `pay_period_end_date`, `punch_period_start_ts`, `punch_period_end_ts`) are not punch facts. They stay on the punch row only until their dimensions exist, and a change in them alone does not restage the punch. `transaction_time` is export-file metadata. `source_file_date`, `source_file`, and `last_synced_at` are load audit columns.

Chosen option: **Option B**, because the rolling file repeats each punch and the columns with in-window business corrections are the punch hash, hours, and pay code. The other attributes are accepted as sticky until dimensions replace them.

## Receipts

- **PR:** [dbt-main #518 review thread](https://github.com/JCrew-Engineering/dbt-main/pull/518/changes#r4065544723) — Erik Ferguson accepted the split on 2026-09-21 and asked for this ADR because the dimensions are not built yet
- **Ticket:** DA-4036

## Scope

- `stg_dayforce__jcrew_timeentry` — incremental `to_merge` predicate. Within one run, `QUALIFY` still keeps the latest file for every column; this decision applies only to punches already stored from an earlier run.
- Downstream `int_dayforce__time_entry` and `fact_associate_time_entry` inherit the sticky values. They do not repeat this decision.

## Consequences

- Hours and pay-code corrections inside the 30-day window still merge. Unchanged rolling copies do not.
- A later export that changes only a name, hire or seniority date, org, position, schedule hash, or pay-group field leaves the stored punch unchanged. That is intentional and is the fault point until those dimensions exist.
- `ctrl_fact_time_entry` compares employee names and both schedule hashes, which are outside the merge predicate. A drift limited to those columns will not be restaged, so the control report compares the first stored value.
- `net_hours`, `labour_metric_hours`, and `pay_code_name` do force a restage and are outside the control report, because they are not on the active `t_dayforce` select list.
- Do not widen the predicate to every column without a new decision. When the employee, position, and pay dimensions exist, remove those attributes from the punch rather than adding them to change detection.
