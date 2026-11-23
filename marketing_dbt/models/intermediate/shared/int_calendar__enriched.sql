-- Single marketing calendar (replaces the CDP_JC / CDP / ANALYTICS TIMESUMMARY copies used by the procedures).
-- Fiscal attributes from ANALYTICS."Dim Date", LY / month-name gaps filled from EDWPRD.RPT."Date Exp" (USP_POPULATE_DATE).
with dim_date as (

    select * from {{ ref('stg_edw_reference__dim_date') }}

),

date_exp as (

    select * from {{ ref('stg_edw_reference__date_exp') }}

),

joined as (

    select
        d.id,
        d.date,
        d.fiscal_year_name,
        d.fiscal_year,
        d.fiscal_quarter_name,
        d.fiscal_quarter,
        d.fiscal_month,
        d.fiscal_week_name,
        d.fiscal_week,
        d.fiscal_day_of_month,
        d.fiscal_year_month,
        d.fiscal_day_of_week,
        d.fiscal_day_of_quarter,
        d.fiscal_day_of_year,
        coalesce(d.fiscal_month_name, dx.month) as fiscal_month_name,
        coalesce(d.last_year_id, dx.ly_shift_date_key) as last_year_id,
        coalesce(d.last_year_date, to_date(to_char(dx.ly_shift_date_key), 'YYYYMMDD')) as last_year_date,
        coalesce(d.last_year_unshifted_id, dx.ly_date_key) as last_year_unshifted_id,
        d.calendar_year,
        d.calendar_month,
        d.calendar_month_name,
        d.calendar_quarter,
        d.calendar_week,
        d.calendar_week_name
    from dim_date as d
    left join date_exp as dx
        on dx.date_key = d.id

)

select
    *,
    -- NOTE legacy difference: legacy ranked only FY-2..yesterday; ranking the full calendar keeps the
    -- sequence continuous across fiscal years so "previous week" = sequence - 1 works at year boundaries.
    dense_rank() over (order by fiscal_year, fiscal_week) as fiscal_week_sequence_number,
    max(iff(fiscal_day_of_week = 7 and date < current_date(), date, null)) over () as last_completed_week_end_date,
    iff(date <= last_completed_week_end_date, 1, 0) as completed_week_flag,
    date > current_date() - 1 as is_future_date
from joined
