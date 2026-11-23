WITH source AS (
    SELECT * FROM {{ source('posp', 'TRL_RTRANS') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['organization_id', 'rtl_loc_id', 'business_date', 'wkstn_id', 'trans_seq']) }} AS transaction_id,
    rtl_loc_id AS store_number,
    organization_id AS organization_id,
    business_date AS business_date,
    wkstn_id AS workstation_id,
    trans_seq AS transaction_sequence,
    cust_party_id AS party_id
FROM source
WHERE _fivetran_deleted = FALSE
