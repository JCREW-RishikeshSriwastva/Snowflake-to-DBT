{{
    config(
        materialized = 'incremental',
        unique_key='pk',
        incremental_strategy='merge',
        on_schema_change= 'sync_all_columns'
    )
}}

WITH source AS (
    SELECT * FROM {{ source('edw', 't_store_comp') }}
),

historical AS (
    SELECT
        TRY_TO_DATE(calday, 'YYYYMMDD') AS date_day,
        LPAD(zcmp_plnt, 4, '0') AS store_number,
        DECODE(zcomps_cd, 'C', 1, 0) AS is_comp_flag
    FROM source WHERE date_day < '2025-02-02' AND store_number IS NOT NULL
),

dedup_historical AS (
    SELECT
        date_day,
        store_number,
        is_comp_flag
    FROM historical
    QUALIFY ROW_NUMBER() OVER (PARTITION BY date_day, store_number ORDER BY is_comp_flag DESC) = 1
),

store_comp_historical AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['date_day','store_number']) }} AS pk,
        date_day,
        store_number,
        CASE WHEN is_comp_flag = '1' THEN TRUE
            WHEN is_comp_flag = '0' THEN FALSE
        END AS is_comp_flag,
        CURRENT_TIMESTAMP AS update_ts
    FROM dedup_historical
    {% if is_incremental() %}
    WHERE update_ts > (SELECT MAX(update_ts) AS max_update FROM {{ this }})
    {% endif %}
)

SELECT * FROM store_comp_historical
