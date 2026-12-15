{{ config(materialized='ephemeral') }}

-- Grain: one row per mastercustomerid x source (1 = Madewell CDP, 2 = J.Crew/Factory CDP_JC).
with source_customers as (

    select mastercustomerid, 1 as source from {{ ref('stg_cdp_mw__customersummary') }}
    union
    select mastercustomerid, 2 as source from {{ ref('stg_cdp_jc__customersummary') }}

)

select *
from source_customers
