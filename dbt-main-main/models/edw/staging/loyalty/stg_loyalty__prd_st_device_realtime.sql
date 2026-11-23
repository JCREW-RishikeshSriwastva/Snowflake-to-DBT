WITH source AS (

    SELECT * FROM {{ source('loyalty', 'prd_st_device_realtime') }}

),

renamed AS (

    SELECT 
        TRY_CAST(LTRIM(store_id, '0') AS varchar) AS store_number,
        DATE(left(start_date,8), 'YYYYMMDD') AS start_date,
        TO_TIME((left (right(start_date,4),2) || ':' || right(start_date,2)),'HH24:MI') as start_time,
        CASE
            WHEN UPPER(device_name) IN ('EP01', 'EP 01') THEN 'EP01'
            WHEN UPPER(device_name) IN ('EP02', 'EP 02') THEN 'EP02'
            ELSE device_name
        END AS device_name,
        enter_count AS traffic_in,
        exit_count AS traffic_out,
        sys_code AS system_code,
        record_created_date as updated_at
        FROM source
)

SELECT         
        {{ dbt_utils.generate_surrogate_key
        (['store_number', 'start_date', 'device_name', 'system_code','start_time']) }} as pk,
*
FROM renamed
