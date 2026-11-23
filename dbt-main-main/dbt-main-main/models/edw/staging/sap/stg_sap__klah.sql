-- models/staging/sap/stg_sap__klah.sql

with source as (
    select * from {{ source('sap', 'klah_v') }}
),

renamed as (
    select
        {{ dbt_utils.generate_surrogate_key(['mandt', 'clint']) }} AS pk,
        mandt         as client_id,
        clint         as internal_class_id,
        class         as class_id,
        klart         as class_type,
        statu          as class_status,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    from source
)

select * from renamed
