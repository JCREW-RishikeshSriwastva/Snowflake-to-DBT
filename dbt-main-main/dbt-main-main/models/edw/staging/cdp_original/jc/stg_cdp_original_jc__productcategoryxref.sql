WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('cdp_original_jc', 'productcategoryxref'), quote_identifiers=false) }}
    FROM {{ source('cdp_original_jc', 'productcategoryxref') }}
),

renamed AS (
SELECT

id as product_category_xref_id,
sourceproductnumber as product_id,
sourceproductcategorynumber AS product_category_id,
rowcreated AS row_created,
rowmodified AS row_modified
  
FROM source
)

SELECT
    *
FROM renamed