WITH source AS (
    SELECT * FROM {{ source('posp', 'TRN_TRANS') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['organization_id', 'rtl_loc_id', 'business_date', 'wkstn_id', 'trans_seq']) }} AS transaction_id,
    trans_seq AS transaction_sequence,
    wkstn_id AS workstation_id,
    rtl_loc_id AS store_number,
    end_datetime AS end_datetime,
    TO_DATE(end_datetime) AS calendar_day,
    TO_CHAR(end_datetime, 'HH24') AS sale_hour,
    organization_id AS organization_id,
    business_date AS business_date,
    trans_statcode AS transaction_status_code,
    trans_typcode AS transaction_type_code
FROM source
WHERE _fivetran_deleted = FALSE
