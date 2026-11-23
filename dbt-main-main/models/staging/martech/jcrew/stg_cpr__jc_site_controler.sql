WITH
jc_site_controler AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'site_controler') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM jc_site_controler