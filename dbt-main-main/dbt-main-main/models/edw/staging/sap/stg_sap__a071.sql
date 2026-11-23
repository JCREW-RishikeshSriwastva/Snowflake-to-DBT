WITH

source AS (

    SELECT * FROM 
    {% if var("is_sap_qax") == "true" %}
        {{ source('sap_qx', 'a071_v') }}
    {% else %}
        {{ source('sap', 'a071_v') }}
    {% endif %}

),

renamed AS 
(
    SELECT 
        {{ dbt_utils.generate_surrogate_key(['MANDT','KAPPL', 'VKORG', 'VTWEG', 'WERKS', 'MATNR', 'KSCHL', 'VRKME', 'DATBI']) }} AS pk,
        MANDT as client_id,
        KAPPL as application_id,
        VKORG as sales_organization,
        VTWEG as distribution_channel,
        WERKS as store_number,
        MATNR as material_id,
        KNUMH as condition_number,
        KSCHL as condition_type,
        VRKME as sales_uom,
        DATAB as valid_from,
        DATBI as valid_to,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag()}}

    FROM source
)

SELECT * FROM renamed