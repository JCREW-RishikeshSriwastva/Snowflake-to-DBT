WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('cdp_original_jc', 'productcategorysummary'), quote_identifiers=false) }}
    FROM {{ source('cdp_original_jc', 'productcategorysummary') }}
),

renamed AS (
SELECT

    id AS product_category_id,
    level1code AS division_code,
    level1name as division_name,
    level2code as line_code,
    level2name as line_name,
    level3code as department_code,
    level3name as department_name,
    level4code as class_code,
    level4name as class_name,
    level5code as subclass_code,
    level5name as subclass_name,
    rowcreated AS row_created,
    rowmodified AS row_modified
  
FROM source
)

SELECT
    *
FROM renamed