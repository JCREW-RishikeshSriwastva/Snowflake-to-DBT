WITH

source AS (

    SELECT * FROM 
    {% if var("is_sap_qax") == "true" %}
        {{ source('sap_qx', 'a073_v') }}
    {% else %}
        {{ source('sap', 'a073_v') }}
    {% endif %}

),

renamed AS 
(
    SELECT 
        {{ dbt_utils.generate_surrogate_key(['MANDT','KAPPL','KSCHL', 'VKORG', 'VTWEG', 'MATNR', 'VRKME', 'DATBI']) }} AS pk,
        VKORG as sales_organization,
        VTWEG as distribution_channel,
        MATNR as material_id,
        MANDT as client_id,
        KNUMH as condition_number,
        KSCHL as condition_type,
        KAPPL as application_id,
        VRKME as sales_uom,
        DATAB as valid_from,
        DATBI as valid_to,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag()}}
    FROM source
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY sales_organization, distribution_channel, material_id, client_id, condition_number, condition_type,
        application_id, sales_uom, valid_from
        ORDER BY valid_to DESC
    ) = 1
)

select * from renamed
