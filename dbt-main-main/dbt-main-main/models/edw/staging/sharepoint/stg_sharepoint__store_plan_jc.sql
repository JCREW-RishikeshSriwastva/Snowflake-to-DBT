{{
    config(
        materialized="incremental",
        unique_key= "pk",
        incremental_strategy = "merge",
        merge_exclude_columns = ["created_at"],
        full_refresh=False
    )
}}
WITH source AS (
    SELECT * FROM {{ source('src_sharepoint_finance','store_plan_jc') }}
)
,

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['DATE', 'STORE','IP_SS']) }} AS pk,
        TO_DATE(TO_CHAR(date), 'YYYYMMDD') AS store_plan_date,
        cast(store as varchar) as store_number,
        ip_ss,
        TRY_CAST(amt AS FLOAT) AS amount,
        current_timestamp() AS created_at,
        current_timestamp() AS updated_at
    FROM source
)

SELECT * FROM renamed
