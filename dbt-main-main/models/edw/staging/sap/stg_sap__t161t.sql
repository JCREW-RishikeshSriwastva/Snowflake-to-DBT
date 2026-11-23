WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't161t_v')) }}
    FROM {{ source('sap', 't161t_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'spras', 'bstyp', 'bsart']) }} AS pk,
        mandt AS client_id,
        spras AS language_key,
        bstyp AS purchasing_document_category,
        bsart AS document_type,
        batxt AS document_type_desc,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
