WITH
mw_mh_productline_raw AS (
    SELECT *
    FROM {{ source('src_mw_mif_raw', 'jc_mh_productline') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM mw_mh_productline_raw