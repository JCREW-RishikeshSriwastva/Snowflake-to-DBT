-- models/staging/sap/stg_sap__t023t.sql

with source as (
    select * from {{ source('sap', 't023t_v') }}
),

renamed as (
    select
        {{ dbt_utils.generate_surrogate_key(['mandt', 'spras','matkl']) }} AS pk,
        mandt     as client_id,
        spras     as language_key,
        matkl     as material_group_code,
        wgbez     as material_group_description,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    from source
)

select * from renamed
