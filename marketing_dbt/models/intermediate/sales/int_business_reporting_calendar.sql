{{ config(materialized='table', tags=['jc', 'mw']) }}

with calendar as (

    select * from {{ ref('int_calendar__enriched') }}

),

-- Last completed fiscal week end (latest fiscal day 7 before today); moves forward every week.
last_completed_week as (

    select max(id) as end_date_id
    from calendar
    where to_date(date) = last_completed_week_end_date

),

-- Fiscal week ending in the last 7 days (each attribute takes its own MAX, as the procedure's separate lookups do).
current_week as (

    select
        max(fiscal_week) as fiscal_week,
        max(fiscal_month) as fiscal_month,
        max(fiscal_quarter) as fiscal_quarter,
        max(fiscal_year) as fiscal_year,
        max(fiscal_year) - 1 as ly_fiscal_year
    from calendar
    where to_date(date) <= current_date()
      and to_date(date) >= current_date() - 7
      and fiscal_day_of_week = 7

)

select cw.*, lw.end_date_id
from current_week as cw
cross join last_completed_week as lw
