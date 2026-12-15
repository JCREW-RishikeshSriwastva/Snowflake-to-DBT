{{ config(materialized='ephemeral') }}

-- J.Crew and Factory business-review transaction fact (first statement of USP_POPULATE_MON_BIZ_JC_AGG ->
-- RPT."Transaction Biz"). Feeds fct_business_monthly_summary__jc.
-- Calendar: CDP_JC.PUBLIC.TIMESUMMARY -> int_calendar__enriched (TRANSACTIONTIMESTAMPFK is the YYYYMMDD date id).
-- Grain: one row per master customer x transaction x date x brand and JCFA status types x brand x channel x price type x product
-- category hash (legacy GROUP BY 1..10).
with transactions as (

    select t.*
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    inner join {{ ref('int_calendar__enriched') }} as c
        on c.id = t.transactiontimestampfk
    where c.fiscal_year >= {{ var('marketing_fact_start_fiscal_year') }}
      and t.subtype in ('Shipped', 'Demand')

),

customers as (

    select mastercustomerid
    from {{ ref('stg_cdp_jc__customersummary') }}
    where buyeridentification = 'Identified'

),

-- Legacy match: products LEFT JOIN every category (PRODUCTCATEGORYXREF is one-to-many), so a product with several
-- categories yields one row per category. Reproduced exactly.
product_categories as (

    select
        p.id as productid,
        pc.level1name,
        pc.level2name,
        pc.level3name
    from {{ ref('stg_cdp_jc__productsummary') }} as p
    left join {{ ref('stg_cdp_jc__productcategoryxref') }} as x
        on x.productid = p.id
    left join {{ ref('stg_cdp_jc__productcategorysummary') }} as pc
        on pc.id = x.productcategoryid

),

lines as (

    select
        ci.customer_id::number(10, 0) as master_customer_key,
        hash(t.transactionid)::number(19, 0) as transaction_id,
        t.transactiontimestampfk::number(38, 0) as transaction_date,
        case t.c_statustypebrandfm when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end::number(1, 0)
            as status_type_brand_fiscal_month,
        case t.c_statustypebrandfq when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end::number(1, 0)
            as status_type_brand_fiscal_quarter,
        case t.c_statustypebrandfy when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end::number(1, 0)
            as status_type_brand_fiscal_year,
        case t.c_statustypefm when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end::number(1, 0)
            as status_type_jcfa_fiscal_month,
        case t.c_statustypefq when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end::number(1, 0)
            as status_type_jcfa_fiscal_quarter,
        case t.c_statustypefy when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end::number(1, 0)
            as status_type_jcfa_fiscal_year,
        case os.level1name when 'JCrew' then 1 when 'Factory' then 2 when 'Madewell' then 3 end::number(1, 0) as brand,
        case os.type when 'Physical' then 1 when 'Digital' then 2 end::number(1, 0) as channel,
        case t.c_fpmditem when 'F' then 1 when 'P' then 2 when 'M' then 3 else 0 end::number(1, 0) as price_type,
        abs(to_number(hash(
            ifnull(to_varchar(pc.level1name), '') || ' | '
            || ifnull(to_varchar(pc.level2name), '') || ' | '
            || ifnull(to_varchar(pc.level3name), '')
        )))::number(38, 0) as product_id,
        sum(t.salerevenue)::float as sale_revenue,
        sum(t.salerevenue - t.costbasis)::float as margin
    from transactions as t
    inner join {{ ref('dim_passport_customer') }} as ci
        on ci.mastercustomerid = t.mastercustomerid
    inner join customers as cs
        on cs.mastercustomerid = t.mastercustomerid
    inner join {{ ref('stg_cdp_jc__organizationsummary') }} as os
        on os.id = t.organizationid
    left join product_categories as pc
        on pc.productid = t.productid
    group by all

)

select
    *,
    -- Legacy match: the summary joins this rank to the key carried by fct_marketing_loyalty__jc.
    -- The mart data test checks that overlapping ranks refer to the same customer and date.
    dense_rank() over (order by master_customer_key, transaction_date) as loyalty_key
from lines
