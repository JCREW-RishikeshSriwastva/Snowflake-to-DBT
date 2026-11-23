{{ config(materialized = 'view') }}

WITH dates AS (

    {{ dbt_utils.date_spine(
        datepart="day",
        start_date="cast('2013-01-01' as date)",
        end_date="dateadd(week, 53, date_trunc('year', current_date) + interval '2 year' - interval '1 day')"
       )
    }}

)

SELECT
    date_day,
    CAST(REPLACE(TO_CHAR(date_day, 'YYYY-MM-DD'), '-', '') AS int) AS date_id,

    -- day
    CAST(DATE_PART('dow', date_day) AS int) AS day_of_week,
    {{ day_name('day_of_week') }} AS day_name,
    {{ abbreviate_day('day_name') }} AS day_name_short,
    {{ is_weekday('day_name') }} AS is_weekday,
    DATE_PART('doy', date_day) AS day_of_year,

    -- week
    CAST(DATE_TRUNC('week', date_day) AS date) AS week_start_date,
    CASE
        WHEN day_of_week = 7 THEN date_day
        ELSE DATEADD('day', -1, week_start_date)
    END AS week_start_date_sun,
    CAST(DATEADD('day', 6, DATE_TRUNC('week', date_day)) AS date) AS week_end_date,
    DATEADD('day', 6, week_start_date_sun) AS week_end_date_sat,
    ROUND(((EXTRACT(DAY FROM date_day) - 1) / 7 + 1)) AS week_of_month,

    -- month
    CAST(DATE_PART('month', date_day) AS int) AS month_of_year,
    {{ month_name('month_of_year') }} AS month_name,
    {{ abbreviate_month('month_name') }} AS month_name_short,

    CAST(DATE_TRUNC('month', date_day) AS date) AS month_start_date,
    CAST(DATEADD('day', '-1', DATEADD('month', '1', DATE_TRUNC('month', date_day))) AS date) AS month_end_date,

    -- year
    CAST(DATE_PART('year', date_day) AS int) AS year_number
FROM
    dates
ORDER BY date_id
