{{ config(materialized='view') }}

WITH legacy AS (

    SELECT

        date_key,
        day_of_week,
        day_of_period,
        fisc_week_num,
        week_of_month,
        fisc_period_num,
        fisc_qtr_num,
        fisc_half_num,
        season,
        fisc_year_num,
        day_of_qtr,
        COALESCE(LOWER(week_day) = 'y', FALSE) AS is_weekday

    FROM edwprd.data.dim_date

),

dim_retail_calendar AS (

    SELECT

        date_id,
        day_of_week,
        day_of_period,
        is_weekday,
        week_number,
        week_of_period,
        period_number,
        quarter_number,
        half_number,
        season_display_name,
        year_number,
        day_of_quarter

    FROM {{ ref('dim_retail_calendar') }}
)

SELECT v2.date_id AS mismatching_date


FROM legacy AS v1

LEFT OUTER JOIN dim_retail_calendar AS v2
    ON v1.date_key = v2.date_id

WHERE v1.day_of_week != v2.day_of_week
    OR v1.day_of_period != v2.day_of_period
    OR v1.is_weekday != v2.is_weekday
    OR v1.fisc_week_num != v2.week_number
    OR v1.week_of_month != v2.week_of_period
    OR v1.fisc_period_num != v2.period_number
    OR v1.fisc_qtr_num != v2.quarter_number
    OR v1.fisc_half_num != v2.half_number
    OR v1.fisc_year_num != v2.year_number
    OR v1.day_of_qtr != v2.day_of_quarter
