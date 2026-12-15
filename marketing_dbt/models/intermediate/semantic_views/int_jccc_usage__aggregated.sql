{{ config(materialized='ephemeral') }}

-- JCCC (credit card) usage counts per location and day (replaces EDW_MARKETING_PRD.ANALYTICS."JCCC Usage Agg").
-- Legacy: Madewell and J.Crew shipped / demand transactions from 20230129, joined to RPT."ORGANIZATION SUMMARY"
-- ("Location Key" = its persisted Id). Only J.Crew rows carry the card-holder and card-used flags.
with retail_customer_trans as (

    select distinct
        os.id as "Location Key",
        t.transactiontimestampfk as "Date Key",
        t.mastercustomerid,
        t.c_statustype as "Customer Status",
        t.transactionid,
        case when coalesce(c.email, '') = '' then 'N' else 'Y' end as "Email Capture Flag",
        case when t.transactiondate::date >= cs.c_loyaltysignupdate::date then 'Y' else 'N' end as c_loyaltyflag,
        case when t.mastercustomerid <> '-1' then 'Y' else 'N' end as "Identified Customer Flag",
        case when t.transactiondate::date = cs.c_loyaltysignupdate::date then 'Y' else 'N' end as "Loyalty Conv Flag",
        null as jccc_holder_flag,
        sum(t.salerevenue) + sum(t.tax) as tender_sales,
        null as jccc_card_used
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t
    left join {{ ref('stg_cdp_mw__customersummary') }} as cs
        on t.mastercustomerid = cs.mastercustomerid
    left join {{ ref('stg_cdp_mw__customer') }} as c
        on t.customerid = c.id
    inner join {{ ref('dim_organization_summary') }} as os
        on os.organizationid = t.organizationid
    where t.subtype in ('Shipped', 'Demand')
      and t.transactiontimestampfk >= '20230129'
    group by all

    union all

    select distinct
        os.id as "Location Key",
        t.transactiontimestampfk as "Date Key",
        t.mastercustomerid,
        t.c_statustypebrand as "Customer Status",
        t.transactionid,
        case when coalesce(c.email, '') = '' then 'N' else 'Y' end as "Email Capture Flag",
        case when t.transactiondate::date >= cs.c_loyaltysignupdate::date then 'Y' else 'N' end as c_loyaltyflag,
        case when t.mastercustomerid <> '-1' then 'Y' else 'N' end as "Identified Customer Flag",
        case when t.transactiondate::date = cs.c_loyaltysignupdate::date then 'Y' else 'N' end as "Loyalty Conv Flag",
        case
            when (cs.c_plccflag = 'Y' and date(cs.c_plccsignupdate) <= t.transactiondate::date
                  and (cs.c_plccclosedate is null or date(cs.c_plccclosedate) in ('9999-01-01', '1900-01-01')
                       or cs.c_plccclosedate > t.transactiondate::date))
              or (cs.c_cobrandflag = 'Y' and date(cs.c_cobrandsignupdate) <= t.transactiondate::date
                  and (cs.c_cobrandclosedate is null or date(cs.c_cobrandclosedate) in ('9999-01-01')
                       or cs.c_cobrandclosedate > t.transactiondate::date))
                then 'Y'
            else 'N'
        end as jccc_holder_flag,
        sum(t.salerevenue) + sum(t.tax) as tender_sales,
        case when (t.c_plccflag in ('1', '3') or t.c_cobrandflag = '1') then 'Y' else 'N' end as jccc_card_used
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    left join {{ ref('stg_cdp_jc__customersummary') }} as cs
        on t.mastercustomerid = cs.mastercustomerid
    left join {{ ref('stg_cdp_jc__customer') }} as c
        on t.customerid = c.id
    inner join {{ ref('dim_organization_summary') }} as os
        on os.organizationid = t.organizationid
    where t.subtype in ('Shipped', 'Demand')
      and t.transactiontimestampfk >= '20230129'
    group by all

)

select
    "Location Key",
    "Date Key",
    count(distinct case when jccc_holder_flag = 'Y' then transactionid end) as trans_count_jccc_holders,
    count(distinct case when jccc_holder_flag = 'Y' and jccc_card_used = 'N' then transactionid end) as trans_count_jccc_opportunity
from retail_customer_trans
group by all
