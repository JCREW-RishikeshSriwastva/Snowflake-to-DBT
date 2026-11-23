-- J.Crew / Factory store-preference junk dimension referenced by dim_customer__jc.store_hash_key.
-- The JCFA procedure's return message names RPT."Customer - Store Preference" but its body never builds it;
-- this model follows the MW statement and the dim_customer_store_preference design. Grain: one row per store_hash_key.
with customersummary as (

    select * from {{ ref('stg_cdp_jc__customersummary') }}

),

stores as (

    select id, level3name from {{ ref('stg_cdp_jc__organizationsummary') }}

)

select distinct
    md5(
        coalesce(to_char(a.closeststore), '') || '|' || coalesce(to_char(a.c_closeststorefa), '') || '|'
        || coalesce(to_char(a.c_closeststorejc), '') || '|' || coalesce(to_char(a.closeststoredistancegroup), '') || '|'
        || coalesce(to_char(a.c_distancetocloseststorefa), '') || '|' || coalesce(to_char(a.c_distancetocloseststorejc), '') || '|'
        || coalesce(to_char(a.primarystore), '') || '|' || coalesce(to_char(a.c_primaryphysicalstorejc), '') || '|'
        || coalesce(to_char(a.c_primaryphysicalstorefa), '') || '|' || coalesce(to_char(a.primaryorganization), '')
    ) as store_hash_key,
    a.closeststore as close_store,
    a.c_closeststorefa as closest_store_factory,
    a.c_closeststorejc as closest_store_jcrew,
    a.closeststoredistancegroup as distance_to_closest_store,
    a.c_distancetocloseststorefa as distance_to_closest_store_factory,
    a.c_distancetocloseststorejc as distance_to_closest_store_jcrew,
    a.primarystore as primary_store,
    concat(a.c_primaryphysicalstorejc, ' - ', jc.level3name) as preferred_store_of_purchase_jcrew,
    concat(a.c_primaryphysicalstorefa, ' - ', fa.level3name) as preferred_store_of_purchase_factory,
    a.primaryorganization as primary_sales_channel,
    null::varchar as close_store_mw,
    null::varchar as distance_to_closest_store_mw,
    null::varchar as primary_store_mw,
    null::varchar as preferred_store_of_purchase_mw
from customersummary as a
left join stores as jc
    on jc.id = a.c_primaryphysicalstorejc
left join stores as fa
    on fa.id = a.c_primaryphysicalstorefa
