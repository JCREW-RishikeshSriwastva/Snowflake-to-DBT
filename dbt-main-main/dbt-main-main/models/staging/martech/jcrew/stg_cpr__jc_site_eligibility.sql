WITH
stg_site_eligibility_raw AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'site_eligibility') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
    QUALIFY ROW_NUMBER() OVER (PARTITION BY EAN_UPC ORDER BY _FIVETRAN_SYNCED DESC) = 1 
),

site_eligibility_raw AS (
    SELECT
        EAN_UPC AS SKU,
        JC,
        FA,
        JCPRV,
        FAPRV,
        SALE,
        LOAD_DT
    FROM
        stg_site_eligibility_raw
)

SELECT * FROM site_eligibility_raw