WITH
jc_mh_category_raw AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'jc_mh_category') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM jc_mh_category_raw