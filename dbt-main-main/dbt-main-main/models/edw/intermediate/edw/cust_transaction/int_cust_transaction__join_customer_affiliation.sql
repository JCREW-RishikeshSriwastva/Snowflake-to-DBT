
WITH stg_posp__crm_customer_affiliation AS (
    SELECT 
        party_id,
        organization_id
    FROM {{ ref('stg_posp__crm_customer_affiliation') }}

),

trl_rtrans AS (
    SELECT

        transaction_id,
        organization_id,
        party_id
    FROM {{ ref('stg_posp__trl_rtrans') }}
)

SELECT DISTINCT
    rt.transaction_id,
    rt.party_id AS customer_flag
FROM trl_rtrans rt
LEFT JOIN stg_posp__crm_customer_affiliation as crm
    ON rt.organization_id = crm.organization_id
    AND rt.party_id = crm.party_id
WHERE rt.party_id IS NOT NULL
