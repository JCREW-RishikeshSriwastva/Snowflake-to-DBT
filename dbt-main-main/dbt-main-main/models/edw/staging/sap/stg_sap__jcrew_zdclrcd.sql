WITH source AS (
    SELECT * FROM {{ source('sap', 'jcrew_zdclrcd') }}
),
 renamed_columns as (
    select
        {{ dbt_utils.generate_surrogate_key(['mandt', 'color', 'code']) }} as pk,
        MANDT as client_id,
        concat(color, code) as color_key,
        color as color_id,
        code as color_code,
        code_desc as color_name,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag()}}
    from source
)

select * from renamed_columns
