
WITH source AS (
    SELECT * FROM {{ source('posp', 'TRL_COMMISSION_MOD') }}
    WHERE _fivetran_deleted = FALSE
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['organization_id', 'rtl_loc_id', 'business_date', 'wkstn_id', 'trans_seq']) }} AS transaction_id,
    {{ dbt_utils.generate_surrogate_key(['organization_id', 'rtl_loc_id', 'business_date', 'wkstn_id', 'trans_seq', 'rtrans_lineitm_seq']) }} AS line_item_id,
    organization_id AS organization_id,
    rtl_loc_id AS store_number,
    business_date AS business_date,
    wkstn_id AS workstation_id,
    trans_seq AS transaction_sequence,
    rtrans_lineitm_seq AS retail_transaction_line_item_sequence
FROM source

