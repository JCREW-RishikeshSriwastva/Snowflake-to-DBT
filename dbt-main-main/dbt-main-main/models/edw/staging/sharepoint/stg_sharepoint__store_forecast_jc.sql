{{
    config(
        materialized="incremental",
        unique_key= "pk",
        incremental_strategy = "merge",
        merge_exclude_columns = ["created_at"],
        full_refresh=False
    )
}}
/*
    t_jc_storefcstretdeltamm gets truncated and loaded in the source each day 
    - We want to maintain the most recent state of all rows in the file
    - When a row drops out of the file we still want to have that row available for PowerBI historical reconciliation

    To do this we configure this staging model as an SCD Type 1 
      and prevent it from full refreshing so we never lose columns in 
*/
WITH source AS (
    SELECT * FROM {{ source('src_sharepoint_finance','store_forecast_jc') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['DATE', 'STORE','IP_SS']) }} AS pk,
        TO_DATE(TO_CHAR(date), 'YYYYMMDD') AS store_forecast_date,
        cast(store as varchar) as store_number,
        ip_ss,
        TRY_CAST(amt AS FLOAT) AS amount,
        current_timestamp() AS created_at,
        current_timestamp() AS updated_at
    FROM source
)

SELECT * FROM renamed
