WITH

source AS (

    SELECT * FROM 
    {% if var("is_sap_qax") == "true" %}
        {{ source('sap_qx', 'konp_v') }}
    {% else %}
        {{ source('sap', 'konp_v') }}
    {% endif %}

),

renamed AS 
(
    select 
        {{ dbt_utils.generate_surrogate_key(['MANDT','KNUMH','KOPOS']) }} AS pk,
        MANDT as client_id,
        KNUMH as condition_number,
        KSCHL as condition_type,
        KAPPL as application_id,
        KOPOS as sequence_number,
        KONWA as rate_unit,
        cast(KBETR as number(38,2)) as rate,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    from source
)

select * from renamed

