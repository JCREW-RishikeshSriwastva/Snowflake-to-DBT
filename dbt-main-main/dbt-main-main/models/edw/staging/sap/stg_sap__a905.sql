WITH source AS (

    SELECT * FROM {{ source('sap', 'a905_v') }}

),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['MANDT','KAPPL','KSCHL', 'VKORG', 'MATNR', 'DATBI']) }} AS pk,
        mandt AS client_id,
        kappl AS application_id,
        kschl AS condition_type,
        vkorg AS sales_organization,
        matnr AS material_id,
        datbi AS valid_to,
        datab AS valid_from,
        knumh AS condition_number,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed
