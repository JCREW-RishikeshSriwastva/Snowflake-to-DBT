WITH source AS (
    SELECT * FROM {{ source('sap', 'swor_v') }}
),
 renamed_columns as (
    select
        {{ dbt_utils.generate_surrogate_key(['mandt', 'clint', 'spras', 'klpos']) }} as pk,
        mandt as client_id,
        clint as internal_class_id,
        spras as language_key,
        klpos as characteristic_position,
        kschl as characteristic_name,
        kschg as characteristic_value,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag()}}
    from source
)

select * from renamed_columns
