-- models/staging/sap/stg_sap__dd07t.sql

with source as (
    select * from {{ source('sap', 'dd07t_v') }}
),

renamed as (
    select
        {{ dbt_utils.generate_surrogate_key(['domname', 'as4local', 'ddlanguage', 'valpos', 'as4vers']) }} AS pk,
        domname       as domain_name,
        as4local    as repository_object_status,
        ddlanguage    as language_key,
        valpos        as domain_value_key,
        as4vers     as entry_version,
        ddtext as value_description,
        domvalue_l as language_specific_value,
        glchangetime as last_synced_at,
        {{ is_deleted_flag() }}
    from source
)


select * from renamed
