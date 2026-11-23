WITH source AS (
    SELECT * FROM {{ source('posp', 'TRL_SALE_LINEITM') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['organization_id', 'rtl_loc_id', 'business_date', 'wkstn_id', 'trans_seq']) }} AS transaction_id,
    {{ dbt_utils.generate_surrogate_key(['organization_id', 'rtl_loc_id', 'business_date', 'wkstn_id', 'trans_seq', 'rtrans_lineitm_seq']) }} AS line_item_id,
    item_id AS item_id,
    organization_id AS organization_id,
    TO_BOOLEAN(return_flag) AS return_flag,
    quantity AS quantity,
    gross_amt AS gross_amount,
    extended_amt AS extended_amount,
    net_amt AS net_amount,
    rtl_loc_id AS store_number,
    business_date AS business_date,
    wkstn_id AS workstation_id,
    trans_seq AS transaction_sequence,
    rtrans_lineitm_seq AS retail_transaction_line_item_sequence,
    UPPER(sale_lineitm_typcode) AS sale_line_item_type_code,
    CASE
        WHEN sale_line_item_type_code = 'SALE' THEN 'IN_STORE'
        WHEN sale_line_item_type_code = 'SHIP_SALE' THEN 'IN_STORE'
        WHEN sale_line_item_type_code = 'SEND_SALE' THEN 'IN_STORE'
        WHEN sale_line_item_type_code = 'ORDER' THEN 'SS_ORDER'
        ELSE '' -- original decode statement would've returned NULL
    END AS sale_type_code,
    COALESCE(original_rtl_loc_id, '000') AS original_store_number,
    _fivetran_synced AS last_synced_at
FROM source
WHERE _fivetran_deleted = False
