{{
    config(
        materialized='table',
        unique_key='store_id'
    )
}}

WITH
organization_raw AS (
    SELECT * FROM {{ ref('stg_cdp__jc_organization') }}
    WHERE store_id NOT IN ('F4', 'I0', 'I4', 'R3', 'R5')
)

SELECT
    *,
    CASE
        WHEN brand = 'JCREW' THEN 'JC'
        WHEN brand = 'FACTORY' THEN 'FA'
        WHEN brand = 'MADEWELL' THEN 'MW'
    END AS brand_code
FROM
    organization_raw