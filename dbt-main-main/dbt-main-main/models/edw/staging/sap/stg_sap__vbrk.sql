WITH source AS (
    SELECT 
        {{ dbt_utils.star(from=source('sap','vbrk_v')) }}
    FROM {{ source('sap', 'vbrk_v') }}
),

renamed AS (
    SELECT
        mandt AS client_id,
        vkorg AS sales_organization,
        bukrs AS company_code,
        fkdat AS billing_date,
        xblnr AS reference_document_number,
        vbeln AS billing_document_id,
        vtweg AS distribution_channel,
        fkart AS billing_type_code,
        land1 AS country,
        waerk AS document_currency,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed
