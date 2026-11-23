WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't161_v')) }}
    FROM {{ source('sap', 't161_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'bstyp', 'bsart']) }} AS pk,
        mandt AS client_id,
        bstyp AS purchasing_document_category,
        bsart AS document_type,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
