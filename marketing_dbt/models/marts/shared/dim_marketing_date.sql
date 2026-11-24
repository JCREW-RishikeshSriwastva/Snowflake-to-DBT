-- Marketing date dimension (replaces USP_POPULATE_DATE -> RPT.DATE). Grain: one row per calendar date (id = YYYYMMDD).
-- NOTE legacy difference: legacy kept only FY-2 .. yesterday; the full calendar is kept so year-end, LY and
-- expiration-date lookups always resolve (design D02). is_future_date lets BI keep the "through yesterday" filter.
-- NOTE legacy difference: fiscal_week_sequence_number is renumbered to start at 1 at the first week of the rolling
-- FY-2 window, exactly as the procedure's DENSE_RANK over the filtered rows did. The continuous series in
-- int_calendar__enriched (used for "previous week" joins across the fiscal-year boundary) is unchanged.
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
    -- NULL before the window start (legacy has no rows there).
    iff(c.id >= ws.window_start_id, c.fiscal_week_sequence_number - ws.window_start_sequence_number + 1, null) as fiscal_week_sequence_number,
    c.completed_week_flag,
    c.is_future_date,
    current_timestamp() as last_modified_date
from {{ ref('int_calendar__enriched') }} as c
cross join (
    select
        w.rolling_start_date_id as window_start_id,
        s.fiscal_week_sequence_number as window_start_sequence_number
    from {{ ref('int_calendar__enriched') }} as s
    inner join {{ ref('int_calendar__fiscal_windows') }} as w
        on s.id = w.rolling_start_date_id
) as ws
