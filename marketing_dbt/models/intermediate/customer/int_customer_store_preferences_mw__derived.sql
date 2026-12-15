{{ config(materialized='ephemeral') }}

-- Madewell store-preference junk dimension (second statement of USP_POPULATE_ADHOC_CUSTOMER_MW ->
-- RPT."Customer - Store Preference MW ADHOC"). Grain: one row per store_hash_key.
select distinct
    md5(
        'MW' || '|' || coalesce(to_char(a.closeststore), '') || '|'
        || coalesce(to_char(a.closeststoredistancegroup), '') || '|' || coalesce(to_char(a.primarystore), '')
    ) as store_hash_key,
    null::varchar as close_store,
    null::varchar as closest_store_factory,
    null::varchar as closest_store_jcrew,
    null::varchar as distance_to_closest_store,
    null::varchar as distance_to_closest_store_factory,
    null::varchar as distance_to_closest_store_jcrew,
    null::varchar as primary_store,
    null::varchar as preferred_store_of_purchase_jcrew,
    null::varchar as preferred_store_of_purchase_factory,
    null::varchar as primary_sales_channel,
    a.closeststore as close_store_mw,
    a.closeststoredistancegroup as distance_to_closest_store_mw,
    a.primarystore as primary_store_mw,
    concat(a.primarystore, ' - ', b.level3name) as preferred_store_of_purchase_mw
from {{ ref('stg_cdp_mw__customersummary') }} as a
left join {{ ref('stg_cdp_mw__organizationsummary') }} as b
    on b.id = a.primarystore
