WITH
mw_product_ext_attrib AS (
    SELECT
        STYLE,
        THIRDDPARTYBRAND,
        COUNTRY_SHIP_RESTRICT,
        STYLED_WITH_SKUS,
        SHIP_METHOD_RESTRICT,
        LONG_DESCRIPTION_FIT,
        LONG_DESCRIPTION_TECH
    FROM {{ source('src_mw_mif_raw', 'jc_product_ext_attrib') }}
    WHERE _FIVETRAN_DELETED IS NULL OR _FIVETRAN_DELETED = FALSE
    AND LENGTH(STYLE)=5
)

SELECT * FROM mw_product_ext_attrib