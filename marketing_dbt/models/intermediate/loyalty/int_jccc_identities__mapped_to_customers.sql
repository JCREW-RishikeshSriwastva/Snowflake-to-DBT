-- J.Crew credit card (PLCC / co-brand) identities mapped to CDP_JC master customers
-- (CTE MAP_CUST in PASSPORT COUPON STATS AND USAGE.sql). Grain: mastercustomerid x loyalty id.
with customers as (

    select distinct
        cs.mastercustomerid,
        cs.c_plccpartnerid,
        cs.c_cobrandpartnerid,
        c.c_loyaltyid as loyaltyid,
        cs.c_plccflag,
        cs.c_cobrandflag
    from {{ ref('stg_cdp_jc__customersummary') }} as cs
    left join {{ ref('stg_cdp_jc__mastercustomer') }} as mc
        on mc.mastercustomerid = cs.mastercustomerid
    left join {{ ref('stg_cdp_jc__customer') }} as c
        on c.id = mc.customerid
    where c.c_loyaltyid is not null

),

identities as (

    select * from {{ ref('stg_jccc__identities') }}

)

select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
from identities as i
inner join customers as c
    on c.c_plccpartnerid = i.identity_value
   and c.loyaltyid = i.external_customer_id
where i.identity_type = 'plcc'

union

select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
from identities as i
inner join customers as c
    on c.c_cobrandpartnerid = i.identity_value
   and c.loyaltyid = i.external_customer_id
where i.identity_type = 'cob'
