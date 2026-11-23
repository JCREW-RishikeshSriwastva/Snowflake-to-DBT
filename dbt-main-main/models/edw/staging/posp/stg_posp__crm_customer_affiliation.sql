{{
    config(
        enabled=True,
        materialized = 'table'
    )
}}
WITH source AS (
    SELECT * FROM {{ source('posp', 'CRM_CUSTOMER_AFFILIATION') }}
)

SELECT
    party_id AS party_id,
    organization_id AS organization_id,
    cust_group_id AS customer_group_id
FROM source
WHERE _fivetran_deleted = False
