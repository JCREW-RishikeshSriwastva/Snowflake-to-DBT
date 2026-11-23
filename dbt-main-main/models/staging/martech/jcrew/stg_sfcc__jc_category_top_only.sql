with source_cte as (
    SELECT *
    FROM {{ source('src_jc_sfcc_raw','jc_category_top_nav') }}
)
SELECT
    ID
    ,LINK
    ,LABEL
    ,WORD_CLOUD
    ,PRODUCT_COUNT
    ,LEVEL
    ,IMAGE_URL
    ,FILENAME
    ,LINE_NUM
    ,LASTUPDATED
FROM source_cte