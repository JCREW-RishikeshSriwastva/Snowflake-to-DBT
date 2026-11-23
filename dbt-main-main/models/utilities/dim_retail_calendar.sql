{{
    config(
        materialized='incremental',
        unique_key='date_key',
        incremental_strategy='merge'
    )
}}
WITH base_dates AS (

    SELECT * FROM {{ ref('ref_dates') }}

),

fiscal_dates AS (

    SELECT * FROM {{ ref('ref_fiscal') }}

)

SELECT
    -- base calendar
    base.date_day AS date_key,
    base.date_id,

    -- fiscal day
    {{ day_number(day_name='base.day_name', offset=1) }} AS day_of_week,
    fiscal.fiscal_day_of_year AS day_of_year,
    fiscal.fiscal_day_of_period AS day_of_period,
    fiscal.fiscal_day_of_quarter AS day_of_quarter,
    CAST(CONCAT(fiscal.fiscal_year_number, TO_CHAR(fiscal.fiscal_day_of_year, 'FM000')) AS number) AS yyyyddd,
    base.day_name_short AS day_name,
    base.day_name AS day_display_name,
    (base.date_day = fiscal.fiscal_period_end_date) AS is_last_day_of_period,
    base.is_weekday,
    fiscal.day_counter AS day_counter,

    -- fiscal period (or fiscal month)
    fiscal.fiscal_period_number AS period_number,
    CONCAT('P', period_number) AS period_of_year,
    CAST(CONCAT(fiscal.fiscal_year_number, TO_CHAR(period_number, 'FM00')) AS number) AS yyyypp,
    CONCAT('FY', fiscal.fiscal_year_number, ' ', period_of_year) AS period_name,
    CONCAT('Period ', TO_CHAR(period_number, 'FM00')) AS period_display_name,
    fiscal.period_counter AS period_counter,

    -- fiscal quarter
    fiscal.fiscal_quarter_number AS quarter_number,
    CONCAT('Q', quarter_number) AS quarter_of_year,
    CAST(CONCAT(fiscal.fiscal_year_number, TO_CHAR(quarter_number, 'FM00')) AS number) AS yyyyqq,
    CONCAT('FY', fiscal.fiscal_year_number, ' ', quarter_of_year) AS quarter_name,
    CASE
        WHEN quarter_number = 1 THEN '1st Quarter'
        WHEN quarter_number = 2 THEN '2nd Quarter'
        WHEN quarter_number = 3 THEN '3rd Quarter'
        ELSE '4th Quarter'
    END AS quarter_display_name,
    fiscal.quarter_counter AS quarter_counter,

    -- fiscal half
    CASE
        WHEN fiscal.fiscal_quarter_number IN (1, 2) THEN 1
        ELSE 2
    END AS half_number,
    CONCAT('H', half_number) AS half_of_year,
    CAST(CONCAT(fiscal.fiscal_year_number, TO_CHAR(half_number, 'FM00')) AS number) AS yyyyhh,
    CONCAT('FY', fiscal.fiscal_year_number, ' ', half_of_year) AS half_name,
    CASE
        WHEN half_number = 1 THEN '1st Half'
        ELSE '2nd Half'
    END AS half_display_name,

    -- fiscal season
    CASE
        WHEN fiscal.fiscal_quarter_number IN (1, 2) THEN 1
        ELSE 2
    END AS season_number,
    CONCAT('S', season_number) AS season_of_year,
    CAST(CONCAT(fiscal.fiscal_year_number, TO_CHAR(season_number, 'FM00')) AS number) AS yyyyss,
    CASE
        WHEN season_number IN (1, 2) THEN 'Spring'
        ELSE 'Fall'
    END AS season_display_name,
    CONCAT('FY', fiscal.fiscal_year_number, ' ', season_display_name) AS season_name,

    -- fiscal week
    fiscal.fiscal_week_of_year AS week_number,
    CONCAT('W', week_number) AS fiscal_week,
    CAST(CONCAT(fiscal.fiscal_year_number, TO_CHAR(week_number, 'FM00')) AS number) AS yyyyww,
    CONCAT('FY', fiscal.fiscal_year_number, ' ', fiscal_week) AS week_name,
    CONCAT('Week ', ' ', week_number) AS week_display_name,
    fiscal.fiscal_week_of_period AS week_of_period,

    -- fiscal year
    fiscal.fiscal_year_number AS year_number,
    CONCAT('Y', year_number) AS fiscal_year,
    CONCAT('FY', year_number) AS year_name,
    CONCAT('Year ', year_number) AS year_display_name,
    fiscal.year_counter AS year_counter

FROM fiscal_dates AS fiscal
LEFT JOIN base_dates AS base ON (fiscal.date_day = base.date_day)

{% if is_incremental() %}
    WHERE base.date_day > (SELECT DATEADD('week', -3, MAX(date_key)) AS max_date_key FROM {{ this }})
{% endif %}
