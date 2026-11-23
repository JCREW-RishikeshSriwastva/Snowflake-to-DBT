{{
    config(
        materialized='table'
    )
}}

WITH
hash_base2_ext_raw AS (
    SELECT
        STYLE AS STYLE_B2E,
        BASE2EXT
    FROM {{ ref('int_mif__mw_style_raw') }}
    WHERE BASE2EXT!=''
),

hash_base2_ext AS (
    SELECT
        STYLE_B2E,
        value AS REL_B2E
    FROM hash_base2_ext_raw,
    LATERAL FLATTEN(input => SPLIT(BASE2EXT,','))
    WHERE TRIM(NVL(REL_B2E,''))!=''
),

hash_ext2_base AS (
    SELECT
        STYLE AS STYLE_E2B,
        LABEL,
        EXT2BASE AS REL_E2B
    FROM {{ ref('int_mif__mw_style_raw') }}
    WHERE EXT2BASE!=''
),

int_style_ext_e2b AS (
    SELECT
        STYLE_E2B AS EXT,
        LABEL,
        REL_E2B AS BASE,
    FROM hash_ext2_base e2b
    LEFT JOIN hash_base2_ext_raw b2e on e2b.STYLE_E2B=b2e.BASE2EXT
    WHERE NVL(REL_E2B,'')!=''
    AND NVL(STYLE_B2E,'')!=''
),

int_style_ext_b2e AS (
    SELECT
        REL_B2E AS EXT,
        LABEL,
        REL_E2B AS BASE
    FROM hash_base2_ext b2e
    LEFT JOIN hash_ext2_base e2b on b2e.REL_B2E=e2b.STYLE_E2B
    WHERE LENGTH(TRIM(NVL(b2e.REL_B2E,'')))=5
    AND NVL(e2b.STYLE_E2B,'')!=''
),

int_style_ext AS (
    SELECT EXT,LABEL,BASE
    FROM int_style_ext_e2b
    UNION
    SELECT EXT,LABEL,BASE
    FROM int_style_ext_b2e
)


SELECT * FROM int_style_ext