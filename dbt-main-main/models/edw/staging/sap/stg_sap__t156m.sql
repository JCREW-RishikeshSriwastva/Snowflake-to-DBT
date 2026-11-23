WITH source AS (
    SELECT * FROM {{ source('sap', 't156m_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['bustm', 'zustd', 'cnt02']) }} AS pk,
        bustm AS posting_string_for_quantities,
        zustd AS stock_type_modification,
        cnt02 AS consecutive_counter,
        lbbsa AS stock_type_goods_movement_primary,
        kbbsa AS stock_type_goods_movement_complementary,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
