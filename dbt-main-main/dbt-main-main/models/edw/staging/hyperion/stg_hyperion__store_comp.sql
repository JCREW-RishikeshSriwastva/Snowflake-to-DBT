{{
    config(
        materialized = 'view',
        unique_key='pk'
    )
}}

WITH source AS (
    SELECT *
    FROM {{ source('src_hyperion','store_comp') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY period_day, ac_comp_flag, point_of_view, data_load_cube_name ORDER BY update_ts DESC) = 1
),

hyperion_store_comp AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['ac_comp_flag','data_load_cube_name','period_day']) }} AS pk,
        update_ts,
        ac_comp_flag,
        data_load_cube_name,
        period_day,
        point_of_view
    FROM source
)

SELECT * FROM hyperion_store_comp
