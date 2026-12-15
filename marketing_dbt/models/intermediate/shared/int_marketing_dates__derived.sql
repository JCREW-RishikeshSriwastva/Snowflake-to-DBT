{{ config(materialized='ephemeral') }}

-- Marketing date dimension (replaces USP_POPULATE_DATE -> RPT.DATE). Grain: one row per calendar date (id = YYYYMMDD).
-- Same logic as the procedure: the fiscal calendar (ANALYTICS."Dim Date" with the EDWPRD "Date Exp" fill-ins, see
-- int_calendar__enriched), restricted to dates from the first day of fiscal year (current FY - 2) through yesterday;
-- "Fiscal Week Sequence Number" is a DENSE_RANK over those rows only; "Completed Week Flag" is 1 for dates up to the
-- fiscal week end that falls in the last 7 days (before today).
with calendar as (

    select * from {{ ref('int_calendar__enriched') }}

),

window_start as (

    select rolling_start_date_id as start_id
    from {{ ref('int_calendar__fiscal_windows') }}

),

completed_week_end as (

    select max(to_date(date)) as week_end
    from calendar
    where to_date(date) >= current_date() - 7
      and to_date(date) < current_date()
      and fiscal_day_of_week = 7

)

select
    c.id,
    c.fiscal_year_name,
    c.fiscal_year,
    c.fiscal_quarter_name,
    c.fiscal_quarter,
    c.fiscal_month,
    c.fiscal_week_name,
    c.fiscal_week,
    c.date,
    c.fiscal_day_of_month,
    c.fiscal_year_month,
    c.fiscal_day_of_week,
    c.fiscal_day_of_quarter,
    c.fiscal_day_of_year,
    c.fiscal_month_name,
    c.last_year_id,
    c.last_year_date,
    c.last_year_unshifted_id,
    c.calendar_year,
    c.calendar_month,
    c.calendar_month_name,
    c.calendar_quarter,
    c.calendar_week,
    c.calendar_week_name,
    dense_rank() over (order by c.fiscal_year, c.fiscal_week) as fiscal_week_sequence_number,
    iff(to_date(c.date) <= w.week_end, 1, 0) as completed_week_flag,
    current_timestamp() as last_modified_date
from calendar as c
cross join window_start as s
cross join completed_week_end as w
where to_date(c.date) <= current_date() - 1
  and c.id >= s.start_id
