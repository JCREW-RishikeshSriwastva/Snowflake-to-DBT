WITH
jc_sku_plan_raw AS (
    SELECT
        STYLE || '_' || COLOR_CD || '_' || SIZE_ID ||'_' ||EDITION AS STYLE_EDITION,
        EAN_UPC,
        STYLE,
        EDITION,
        COLOR_CD,
        SIZE_ID,
        DEBUT_DATE,
        PLAN_UNITS,
        COLOR_PCT,
        SIZE_PCT,
        PRICE,
        LOAD_DT,
        PROC_ID,
        VARIANT,
        CNTX_DT,
        DEBUTEDITION,
        EDITIONDATE
    FROM {{ source('src_jc_cpr_raw', 'jc_sku_plan') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE) and ean_upc is not null
)

SELECT * FROM jc_sku_plan_raw