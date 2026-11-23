WITH stg_mw_lily_attributes AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'mw_lily_attributes') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY EAN_UPC,ATTRIBUTE,VALUE ORDER BY _FIVETRAN_SYNCED DESC) = 1
    
),

mw_lily_attributes AS (
    SELECT
        ATTRIBUTE,
        EAN_UPC,
        VALUE,
        STYLE_COLOR,
        MODIFY_DT,
        LOAD_DT
    FROM stg_mw_lily_attributes
    WHERE ACTIVE_IND = 'Y'
    AND (_FIVETRAN_DELETED IS NULL OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM stg_mw_lily_attributes