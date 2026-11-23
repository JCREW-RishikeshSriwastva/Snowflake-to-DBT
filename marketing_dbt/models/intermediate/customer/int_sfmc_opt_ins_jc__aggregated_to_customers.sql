-- SFMC (Salesforce contact) J.Crew / Factory email opt-in per CDP_JC master customer (CTE SFMC_OPT_IN, Adhoc Customer.sql).
-- Grain: one row per mastercustomerid.
select
    mc.mastercustomerid,
    max(iff(c.jc_optin_c = true and c.jc_optin_update_date_c is not null, 'Yes', 'No')) as sfmc_jc_opt_in,
    max(iff(c.fa_optin_c = true and c.fa_optin_update_date_c is not null, 'Yes', 'No')) as sfmc_fa_opt_in
from {{ ref('stg_salesforce__contact') }} as c
inner join {{ ref('stg_cdp_jc__mastercustomer') }} as mc
    on mc.customerid = c.id
where (c.jc_optin_c = true and c.jc_optin_update_date_c is not null)
   or (c.fa_optin_c = true and c.fa_optin_update_date_c is not null)
group by mc.mastercustomerid
