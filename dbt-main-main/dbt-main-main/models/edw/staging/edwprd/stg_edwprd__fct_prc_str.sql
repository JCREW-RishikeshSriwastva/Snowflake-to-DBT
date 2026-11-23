WITH source AS (
    SELECT
        salesorg,
        distr_chan,
        plant,
        material,
        validfrom,
        validto,
        knart,
        zmkdnstat,
        zvmsta,
        amount
    FROM {{ source('edwprd', 'fct_prc_str') }}
)

SELECT
    salesorg AS sales_organization,
    distr_chan AS distribution_channel,
    plant AS store_number,
    material AS material_id,
    CAST(CONCAT(SUBSTR(validfrom, 1, 4), '-', SUBSTR(validfrom, 5, 2), '-', SUBSTR(validfrom, 7, 2)) AS DATE) AS valid_from,
    CAST(CONCAT(SUBSTR(validto, 1, 4), '-', SUBSTR(validto, 5, 2), '-', SUBSTR(validto, 7, 2)) AS DATE) AS valid_to,
    COALESCE(knart, '') AS condition_type,
    COALESCE(zmkdnstat, '') AS markdown_status,
    COALESCE(zvmsta, '') AS article_status,
    amount AS rate
FROM source
