WITH 
jc_web_inventory_raw AS (
    SELECT *
    FROM {{ source('src_jc_mif_inv_raw', 'jc_web_inventory') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
),

stg_web_inventory AS (
    SELECT
        SKU,
        INIT_OH_QTY,
        PROTECTED_OO_QTY,
        INIT_OO_QTY,
        PROTECTED_OH_QTY,
        ACTIVE,
        SELLABLE_OH_RTL,
        ID_OO_ACTIVITY,
        SELLABLE_BR_QTY,
        INIT_BR_QTY,
        VARIANT,
        INIT_OO_OMS_QTY,
        SELLABLE_OH_QTY,
        ID_BR_ACTIVITY,
        PO_NUMBER,
        PO_DATE,
        PRODUCT,
        CASE
            WHEN ENABLE_RTL='Y' THEN 'Y'
            ELSE 'N'
        END ENABLE_RTL,
        PROTECTED_BR_QTY,
        ID_OH_ACTIVITY,
        LAST_CHANGE_DATE,
        SELLABLE_OO_QTY,
        BR_FLAG,
        INIT_INVENTORY_RCV_DATE
    FROM jc_web_inventory_raw
)

SELECT * FROM stg_web_inventory