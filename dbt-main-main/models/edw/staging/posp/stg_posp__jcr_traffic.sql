WITH source AS (
    SELECT * FROM {{ source('posp', 'JCR_TRAFFIC') }}
)

SELECT
    rtl_loc_id AS store_number,
    traffic_date AS traffic_date,
    traffic_time,
    CAST(total_in_count as integer) AS total_in_count,
    CAST(total_out_count as integer) AS total_out_count,
    update_date AS update_date,
    dev_loc_id AS device_location_id,
    TO_DATE(traffic_date, 'MMDDYYYY') AS calendar_day,
    SUBSTR(traffic_time, 9, 2) AS sale_hour
FROM source
WHERE _fivetran_deleted = FALSE
