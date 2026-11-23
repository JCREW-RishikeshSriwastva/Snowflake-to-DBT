-- Master-customer loyalty tier at each fiscal week end (replaces rpt.mastercustomer_jc_snapshot_tier (USP_POPULATE_PASSPORT_CUSTOMER_TIER)).
-- Rebuilt in full every run from the persisted weekly history and the current customer -> master mapping, which
-- replaces the procedure's TEMP-copy change detection + delete/insert of affected master customers (design D27).
-- Grain: one row per mastercustomerid x fiscalyear x fiscalweek.
with weekly as (

    select * from {{ ref('int_loyalty_tiers_jc__ranked_by_loyalty_id') }}

),

customer as (

    select id, c_loyaltyid from {{ ref('stg_cdp_jc__customer') }} where c_loyaltyid is not null

),

mastercustomer as (

    select mastercustomerid, customerid from {{ ref('stg_cdp_jc__mastercustomer') }} where customerid is not null

)

select
    c.id,
    l.loyalty_id,
    l.loyalty_tier,
    l.fiscalyear,
    l.fiscalmonth,
    l.fiscalquarter,
    l.fiscalweek,
    l.date,
    l.week_seq,
    l.tier_sort,
    mc.mastercustomerid
from weekly as l
inner join customer as c
    on c.c_loyaltyid = l.loyalty_id
-- NOTE legacy difference: loyalty ids without a CDP master customer were kept with a NULL mastercustomerid, and the
-- two RANK() tie-breaks could keep several rows per master / week; NULL masters are excluded and ROW_NUMBER keeps
-- exactly one row (design D27).
inner join mastercustomer as mc
    on mc.customerid = c.id
qualify row_number() over (
    partition by mc.mastercustomerid, l.fiscalyear, l.fiscalweek
    order by l.tier_sort desc nulls last, l.loyalty_id desc, c.id desc
) = 1
