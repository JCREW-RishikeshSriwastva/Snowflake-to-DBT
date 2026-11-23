{{
  config(
    materialized = "view"
  )
}}

    SELECT
        TO_NUMBER(TO_CHAR(CHANNEL_FORECAST_REVISED.FORECAST_DATE, 'YYYYMMDD')) AS "Date Key",
        distribution_channel as "Location Key",
        Version,
        --'Rev Forecast' AS "Version",

        forecast_date as "Date",
        distribution_channel as "Distribution Channel ID",

        case when distribution_channel in ('R3','F4','R6') then day_break else 0 end as net_r_rev_forecast,
        case when not distribution_channel in ('R3','F4','R6') then day_break else 0 end as dmd_r_rev_forecast


    FROM {{ ref('channel_forecast_revised') }}


