-- SFMC (Salesforce contact) Madewell email opt-in per CDP master customer (CTE SFMC_OPT_IN, Adhoc_Customer_MW.sql).
-- Grain: one row per mastercustomerid.
select
    mc.mastercustomerid,
    'Yes' as sfmc_mw_opt_in
from {{ ref('stg_salesforce__contact') }} as c
inner join {{ ref('stg_cdp_mw__mastercustomer') }} as mc
    on mc.customerid = c.id
where c.mw_optin_c = true
  and c.mw_optin_update_date_c is not null
group by mc.mastercustomerid
