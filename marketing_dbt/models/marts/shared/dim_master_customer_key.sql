{#-
    Stable integer key per (mastercustomerid, source) across both CDPs (replaces USP_POPULATE_MASTERCUSTOMER_IDS
    -> rpt.mastercustomer_ids). Keys are assigned once and never renumbered: append-only incremental with
    full_refresh=false. Seed the first run from the legacy table (CLONE) to keep the keys BI already uses.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false
    )
}}

-- Grain: one row per mastercustomerid x source (1 = Madewell CDP, 2 = J.Crew/Factory CDP_JC).
with source_customers as (

    select mastercustomerid, 1 as source from {{ ref('stg_cdp_mw__customersummary') }}
    union
    select mastercustomerid, 2 as source from {{ ref('stg_cdp_jc__customersummary') }}

),

new_customers as (

    select s.*
    from source_customers as s
    {% if is_incremental() %}
    where not exists (
        select 1 from {{ this }} as t
        where t.mastercustomerid = s.mastercustomerid
          and t.source = s.source
    )
    {% endif %}

)

select
    mastercustomerid,
    source,
    {% if is_incremental() %}(select coalesce(max(customer_id), 0) from {{ this }}) + {% endif %}dense_rank() over (order by mastercustomerid, source) as customer_id
from new_customers
