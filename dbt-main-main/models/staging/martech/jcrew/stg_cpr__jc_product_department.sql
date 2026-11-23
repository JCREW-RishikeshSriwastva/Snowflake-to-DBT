WITH
jc_mh_department_raw AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'jc_mh_department') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM jc_mh_department_raw