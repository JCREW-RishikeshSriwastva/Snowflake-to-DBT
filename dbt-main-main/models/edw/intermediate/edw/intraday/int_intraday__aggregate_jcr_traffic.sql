WITH store_timezones AS (
    SELECT
        store_number,
        snowflake_timezone
    FROM {{ ref("store") }}
),

traffic_raw AS (
    SELECT
        store_number,
        calendar_day,
        sale_hour,
        traffic_time,
        total_in_count,
        total_out_count,
        CAST(store_number AS varchar) AS store_number_string
    FROM {{ ref("stg_posp__jcr_traffic") }}
    {{ limit_posp_staging('Calendar_Day') }}
        AND update_date >= DATEADD(DAY, -1, CURRENT_DATE())
),

add_timezones AS (
    /*
        traffic_time + calendar_day are what are used to determine the reporting time for this table.
        This is different than the rest of POS. Therefore we need to create a timestamp from these two components
        This timestamp then can be used to do the transformation
    */
    SELECT
        traffic_raw.store_number,
        store_number_string,
        store.snowflake_timezone,
        calendar_day,
        traffic_time,
        IFF(SUBSTR(traffic_time, 9, 5) = '24:00', '00:00', SUBSTR(traffic_time, 9, 5)) AS time_portion,
        CAST(calendar_day AS varchar) || ' ' || time_portion || ':00' AS timestamp_string,
        TO_TIMESTAMP_NTZ(timestamp_string) AS actual_timestamp,
        {{ convert_from_ntz_by_timezone(timestamp_col='actual_timestamp') }} AS actual_timestamp_est,
        sale_hour,
        TO_CHAR(actual_timestamp_est, 'HH24') AS sale_hour_est,
        TO_DATE(actual_timestamp_est) AS calendar_day_est,
        total_in_count,
        total_out_count
    FROM traffic_raw
    LEFT JOIN store_timezones AS store
        ON (traffic_raw.store_number_string = store.store_number)
),

final_aggregated AS (
    SELECT
        store_number,
        calendar_day,
        calendar_day_est,
        sale_hour,
        sale_hour_est,
        SUM(total_in_count) AS traffic_in,
        SUM(total_out_count) AS traffic_out,
    FROM add_timezones
    GROUP BY
        store_number,
        calendar_day,
        sale_hour,
        calendar_day_est,
        sale_hour_est
)

SELECT * FROM final_aggregated
