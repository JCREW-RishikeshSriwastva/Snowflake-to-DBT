{{ config(materialized='ephemeral') }}

with customer as (

    select id, c_loyaltyid from {{ ref('stg_cdp_jc__customer') }} where c_loyaltyid is not null

),

mastercustomer as (

    select mastercustomerid, customerid from {{ ref('stg_cdp_jc__mastercustomer') }} where customerid is not null

),

tiers as (

    select
        c.id,
        l.loyalty_id,
        l.loyalty_tier,
        l.fiscalyear,
        l.fiscalmonth,
        l.fiscalquarter,
        l.fiscalweek,
        l.date,
        l.tier_sort,
        mc.mastercustomerid
    from {{ ref('int_loyalty_tiers_jc__ranked_by_loyalty_id') }} as l
    inner join customer as c
        on c.c_loyaltyid = l.loyalty_id
    -- Legacy match: loyalty ids without a CDP master customer are kept with a NULL mastercustomerid (LEFT JOIN, as
    -- the procedure does). The procedure's two RANK() tie-breaks never produced ties in the legacy table, so
    -- ROW_NUMBER with the same ordering gives the same rows and guarantees one row per master / week.
    left join mastercustomer as mc
        on mc.customerid = c.id
)

select *
from tiers
