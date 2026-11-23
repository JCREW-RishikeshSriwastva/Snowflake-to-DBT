-- models/staging/sap/stg_sap__t134t.sql

with source as (
    select * from {{ source('sap', 't134t_v') }}
),

renamed as (
    select
        {{ dbt_utils.generate_surrogate_key(['mandt', 'spras', 'mtart']) }} AS pk,
        mandt as client_id,
        spras     as language_key,
        mtart     as material_type,
        mtbez     as material_type_description,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    from source
)

select * from renamed
