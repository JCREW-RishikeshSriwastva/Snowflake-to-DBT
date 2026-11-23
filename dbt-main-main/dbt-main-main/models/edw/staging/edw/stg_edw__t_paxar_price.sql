WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('edw', 't_paxar_price')) }}
    FROM {{ source('edw', 't_paxar_price') }}

)

SELECT
    COALESCE(TRIM(doc_num), '') AS purchase_document_id,
    COALESCE(TRIM(doctype), '') AS document_type,
    COALESCE(TRIM(doctype___t), '') AS document_type_desc,
    COALESCE(TRIM(plant), '') AS store_number,
    COALESCE(TRIM(vendor), '') AS vendor_id,
    COALESCE(TRIM(vendor___t), '') AS vendor_name,
    COALESCE(TRIM(zgeneric), '') AS generic_id,
    TRY_TO_NUMBER(TRIM(zsend_cnt)) AS document_revision,
    TRY_TO_TIMESTAMP_NTZ(TRIM(zupd_dtim), 'YYYYMMDDHH24MISS') AS push_timestamp,
    ROUND(COALESCE(zorigrtl, 0), 2) AS push_price,
    ROUND(COALESCE(zvrretail, 0), 2) AS sell_price,
    update_ts AS updated_at
FROM source
