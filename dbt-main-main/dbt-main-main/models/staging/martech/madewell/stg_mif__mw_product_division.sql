WITH
mw_mh_division_raw AS (
    SELECT *
    FROM {{ source('src_mw_mif_raw', 'jc_mh_division') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM mw_mh_division_raw