WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('cdp_original_jc', 'organizationsummary'), quote_identifiers=false) }}
    FROM {{ source('cdp_original_jc', 'organizationsummary') }}
),

renamed AS (
    SELECT
        sourceorganizationnumber AS store_number,
        LEVEL1NAME AS brand,
        LEVEL2CODE AS distribution_channel,
        LEVEL3NAME AS store_name,
        TYPE AS store_type,
        city,
        zip,
        state,
        country,
        status,
        ROWCREATED AS row_created,
        ROWMODIFIED AS row_modified,
        C_STOREOPENDATE AS store_open_date,
        C_STORECLOSEDATE AS store_close_date

    FROM source
)

SELECT
    *
FROM renamed