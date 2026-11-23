-- Demand / shipped J.Crew + Factory transactions aggregated to order (CTE DMD_TRANS in PASSPORT COUPON STATS AND USAGE.sql).
-- Grain: one row per transactionid (plus the order-level attributes it is grouped by).
with transactions as (

    select * from {{ ref('stg_cdp_jc__transactionsummary') }}
    where subtype in ('Shipped', 'Demand')

),

calendar as (

    select id, date, fiscal_year from {{ ref('int_calendar__enriched') }}

)

select
    ts.transactionid,
    ts.mastercustomerid,
    ts.c_loyaltyflag,
    ts.c_loyaltytier,
    t.id as transaction_date_id,
    o.type as channel,
    o.c_brand,
    o.id as organization_id,
    -- NOTE legacy difference: legacy flagged customers with c_employeeflag = 'Y' AND an employee end date
    -- (i.e. former employees). Employee status is now evaluated as of the transaction date (design D08),
    -- the same rule fct_transaction uses for "Employee Status at Transaction".
    iff(c.c_employeeflag = 'Y'
        and date(c.c_employeestartdate) <= t.date
        and (c.c_employeeenddate is null or date(c.c_employeeenddate) >= t.date), 1, 0) as employee_flag,
    ts.c_statustypebrand,
    -- D07: accept both 'Y' and numeric tender codes (legacy compared varchar flags to 1/3 and 1).
    (ts.c_plccflag = 'Y' or try_to_number(ts.c_plccflag) in (1, 3)) as is_plcc_tender,
    (ts.c_cobrandflag = 'Y' or try_to_number(ts.c_cobrandflag) = 1) as is_cobrand_tender,
    sum(ts.salerevenue) as salerevenue,
    sum(ts.quantity) as quantity,
    sum(ts.costbasis) as costbasis,
    max(ts.c_rewardsredeemed) as rewards
from transactions as ts
inner join calendar as t
    on t.date = date(ts.transactiondate)
left join {{ ref('stg_cdp_jc__customersummary') }} as c
    on c.mastercustomerid = ts.mastercustomerid
left join {{ ref('stg_cdp_jc__organizationsummary') }} as o
    on o.id = ts.organizationid
where t.fiscal_year >= {{ var('coupon_demand_start_fiscal_year') }}
group by all
