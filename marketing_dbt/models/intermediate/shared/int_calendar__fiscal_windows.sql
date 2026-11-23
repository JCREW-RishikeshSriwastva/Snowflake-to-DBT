-- One row of calendar-derived window parameters that the procedures computed in DECLARE blocks
-- or hardcoded (FY2026 / 2023 / snapshot dates). Recomputed every run, so nothing rolls over by hand.
with calendar as (

    select * from {{ ref('int_calendar__enriched') }}

),

last_completed_week as (

    -- Latest fiscal week end strictly before today (LastCompletedDate / EndDate in the loyalty procedures).
    select
        id as last_completed_week_end_id,
        date as last_completed_week_end_date,
        fiscal_year as last_completed_fiscal_year,
        fiscal_week as last_completed_fiscal_week,
        fiscal_week_sequence_number as last_completed_week_sequence_number
    from calendar
    where fiscal_day_of_week = 7
      and date < current_date()
    qualify row_number() over (order by date desc) = 1

),

reference_week as (

    -- Fiscal year of the week end in (today - 7, today]: the procedures' FY-2 anchor.
    select fiscal_year as reference_fiscal_year
    from calendar
    where fiscal_day_of_week = 7
      and date <= current_date()
    qualify row_number() over (order by date desc) = 1

),

fiscal_year_starts as (

    select
        fiscal_year,
        min(id) as fiscal_year_start_id,
        min(date) as fiscal_year_start_date
    from calendar
    group by fiscal_year

)

select
    l.last_completed_week_end_id,
    l.last_completed_week_end_date,
    l.last_completed_fiscal_year,
    l.last_completed_fiscal_week,
    l.last_completed_week_sequence_number,
    r.reference_fiscal_year,
    fy2.fiscal_year_start_id as rolling_start_date_id,
    fy2.fiscal_year_start_date as rolling_start_date,
    (
        select min(fiscal_year_start_id)
        from fiscal_year_starts
        where fiscal_year >= {{ var('marketing_fact_start_fiscal_year') }}
    ) as fact_start_date_id
from last_completed_week as l
cross join reference_week as r
left join fiscal_year_starts as fy2
    on fy2.fiscal_year = r.reference_fiscal_year - 2
