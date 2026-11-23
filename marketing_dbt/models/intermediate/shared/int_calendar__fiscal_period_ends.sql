-- Last fiscal week-end date of every fiscal month / quarter / year, capped at the last completed
-- week end (current periods use the latest completed week). Replaces SNAPSHOT_DATE_MONTH / _QUARTER /
-- _YEAR in the loyalty tier procedures.
with calendar as (

    select * from {{ ref('int_calendar__enriched') }}

),

windows as (

    select * from {{ ref('int_calendar__fiscal_windows') }}

),

week_ends as (

    select c.*
    from calendar as c
    cross join windows as w
    where c.fiscal_day_of_week = 7
      and c.id <= w.last_completed_week_end_id

)

select
    'month' as period_grain,
    fiscal_year,
    fiscal_quarter,
    fiscal_month,
    max(date) as period_end_date
from week_ends
group by fiscal_year, fiscal_quarter, fiscal_month

union all

select
    'quarter' as period_grain,
    fiscal_year,
    fiscal_quarter,
    null as fiscal_month,
    max(date) as period_end_date
from week_ends
group by fiscal_year, fiscal_quarter

union all

select
    'year' as period_grain,
    fiscal_year,
    null as fiscal_quarter,
    null as fiscal_month,
    max(date) as period_end_date
from week_ends
group by fiscal_year
