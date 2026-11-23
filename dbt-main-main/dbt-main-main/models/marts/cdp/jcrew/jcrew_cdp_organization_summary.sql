{{
    config(
        materialized='table',
        tags=['cdp']
    )
}}

SELECT *
FROM 
    {{ ref('int_cdp__jc_organization') }}