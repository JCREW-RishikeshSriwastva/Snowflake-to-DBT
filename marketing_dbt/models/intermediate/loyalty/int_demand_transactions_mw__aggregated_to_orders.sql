-- Demand / shipped Madewell transactions aggregated to order (CTE DMD_TRANS in MADEWELL COUPON STATS AND USAGE.sql).
-- Grain: one row per transactionid (plus the order-level attributes it is grouped by).
-- NOTE legacy difference: legacy inner-joined CUSTOMERSUMMARY, ORGANIZATIONSUMMARY and RPT."ORGANIZATION SUMMARY",
-- silently dropping orders without a match; these are left joins now (design D37, as in the Passport procedure).
with transactions as (

    select * from {{ ref('stg_cdp_mw__transactionsummary') }}
    where subtype in ('Shipped', 'Demand')
      and transactiontimestampfk >= {{ var('coupon_demand_start_date_id_mw') }}

),

calendar as (

    select id, date from {{ ref('int_calendar__enriched') }}

)

select
    ts.transactionid,
    ts.mastercustomerid,
    substr(ts.c_loyaltyflag, 5) as loyalty_id,
    ts.c_loyaltytier,
    ts.transactiontimestampfk as transaction_date_id,
    case when o.type = 'Digital' then 'Direct' when o.type = 'Physical' then 'Retail' end as channel,
    o.c_brand,
    o.id as organization_id,
    -- NOTE legacy difference: employee status as of the transaction date (design D08); legacy used
    -- c_employeeflag = 'Y' AND end date not null.
    iff(c.c_employeeflag = 'Y'
        and date(c.c_employeestartdate) <= t.date
        and (c.c_employeeenddate is null or date(c.c_employeeenddate) >= t.date), 1, 0) as employee_flag,
    case ts.c_statustype when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
    sum(ts.salerevenue) as salerevenue,
    sum(ts.quantity) as quantity,
    sum(ts.costbasis) as costbasis,
    max(ts.c_rewardsredeemed) as rewards
from transactions as ts
left join calendar as t
    on t.id = ts.transactiontimestampfk
left join {{ ref('stg_cdp_mw__customersummary') }} as c
    on c.mastercustomerid = ts.mastercustomerid
left join {{ ref('stg_cdp_mw__organizationsummary') }} as o
    on o.id = ts.organizationid
group by all
