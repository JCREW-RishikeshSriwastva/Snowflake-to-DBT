WITH source AS (
    SELECT * FROM {{ source('posp','TRN_POST_VOID_TRANS') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['voided_org_id', 'voided_rtl_store_id', 'voided_business_date', 'voided_wkstn_id', 'voided_trans_id']) }} AS voided_transaction_id,
    trans_seq AS transaction_sequence,
    voided_org_id AS voided_organization_id,
    voided_rtl_store_id AS voided_store_number,
    voided_business_date AS voided_business_date,
    voided_wkstn_id AS voided_workstation_id,
    voided_trans_id AS voided_transaction_sequence
FROM source
WHERE _fivetran_deleted = False
