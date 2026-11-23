WITH source AS (
    SELECT 
        {{dbt_utils.star(from=source('jccc', 'prd_jccc_store_ops'))}}
    FROM {{ source('jccc', 'prd_jccc_store_ops') }}
),

casted AS (
    SELECT
        CAST(record_created_date AS timestamp_tz) AS record_created_date,
        CAST(record_updated_date AS timestamp_tz) AS record_updated_date,
        DATE(application_date, 'YYYYMMDD') AS application_date,
        store_number,
        associate_number,
        application_type,
        CAST(application_entered AS INTEGER) AS application_entered
    FROM source
)

SELECT * FROM casted