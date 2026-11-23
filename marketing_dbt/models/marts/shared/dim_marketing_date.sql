-- Marketing date dimension (replaces USP_POPULATE_DATE -> RPT.DATE). Grain: one row per calendar date (id = YYYYMMDD).
-- NOTE legacy difference: legacy kept only FY-2 .. yesterday; the full calendar is kept so year-end, LY and
-- expiration-date lookups always resolve (design D02). is_future_date lets BI keep the "through yesterday" filter.
select
    id,
    fiscal_year_name,
    fiscal_year,
    fiscal_quarter_name,
    fiscal_quarter,
    fiscal_month,
    fiscal_week_name,
    fiscal_week,
    date,
    fiscal_day_of_month,
    fiscal_year_month,
    fiscal_day_of_week,
    fiscal_day_of_quarter,
    fiscal_day_of_year,
    fiscal_month_name,
    last_year_id,
    last_year_date,
    last_year_unshifted_id,
    calendar_year,
    calendar_month,
    calendar_month_name,
    calendar_quarter,
    calendar_week,
    calendar_week_name,
    fiscal_week_sequence_number,
    completed_week_flag,
    is_future_date,
    current_timestamp() as last_modified_date
from {{ ref('int_calendar__enriched') }}
