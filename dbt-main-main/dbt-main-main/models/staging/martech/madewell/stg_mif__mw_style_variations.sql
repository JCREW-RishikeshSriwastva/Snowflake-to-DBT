WITH
stg_cnctx_prod_info_raw AS (
    SELECT *
    FROM {{ source('src_mw_mif_raw', 'jc_cnctx_prod_info') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY _FIVETRAN_SYNCED DESC) = 1
),

stg_cnctx_prod_info AS (
    SELECT TRIM(ctx.STYLE) AS STYLE,
        RGS_PCT,
        ctx.EXTENDED_SIZE,
        RTRIM(TRIM(ctx.RELATED_PRODUCT),',') AS RELATED_STYLES,
        DIRECT_EXCLUSIVE_IND,
        SEASON,
        YEAR
    FROM stg_cnctx_prod_info_raw ctx
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM stg_cnctx_prod_info