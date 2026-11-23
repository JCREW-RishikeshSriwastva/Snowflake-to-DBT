WITH
jc_lilly_attributes AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'jc_lily_attributes') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
),

style_ext_attrib_jc AS (
    select
        ATTRIBUTE,
        EAN_UPC,
        VALUE,
        STYLE_COLOR,
        MODIFY_DT,
        LOAD_DT,
        ACTIVE_IND
    FROM jc_lilly_attributes
)

SELECT * FROM style_ext_attrib_jc