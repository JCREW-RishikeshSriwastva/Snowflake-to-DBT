/*
================================================================================
 BVT - J.Crew / Factory | File 10: fct_transaction_business__jc (13 checks)
--------------------------------------------------------------------------------
 Business rules mirrored from the model (staging side):
   - fiscal year of TRANSACTIONTIMESTAMPFK >= 2024
   - SUBTYPE in ('Shipped', 'Demand')
   - inner join to DIM_PASSPORT_CUSTOMER (customer key source)
   - inner join to CUSTOMERSUMMARY with BUYERIDENTIFICATION = 'Identified'
   - inner join to ORGANIZATIONSUMMARY
   - left join to product category (one row per category, the legacy fan-out)
   - no exclusion of today (unlike fct_transaction__jc)
   - status types: brand level from C_STATUSTYPEBRANDFM / FQ / FY, combined
     J.Crew + Factory (JCFA) from C_STATUSTYPEFM / FQ / FY
 Physical name: the model is NOT deployed yet. The processed queries use the
   name the model config gives, EDW_MARKETING.DBT_MARKETING.
   FCT_TRANSACTION_BUSINESS__JC, so they fail to compile (object does not
   exist) until the first deployment; staging queries compile today.
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] OVERALL TOTALS                                        (RECONCILIATION)
-- Compares : CDP staging transactions (STG_CDP_JC__TRANSACTIONSUMMARY)
--            vs the fact table FCT_TRANSACTION_BUSINESS__JC
-- Key      : 'ALL' (one single row on each side)
-- TTL_CUST : number of distinct transactions
--            (the fact stores hash(transactionid); a distinct count is equal)
-- DMD      : total sale revenue, rounded to whole currency
-- Filters  : staging - TRANSACTIONTIMESTAMPFK in fiscal year >= 2024, SUBTYPE
--            Shipped or Demand, customer in DIM_PASSPORT_CUSTOMER, buyer is
--            'Identified', store exists in ORGANIZATIONSUMMARY, product
--            category joined as in the model (one row per category);
--            no exclusion of today (the business model has none)
-- Fails if : the two sides differ by more than 5 transactions or 5 revenue
-- Why      : proves the business-review fact keeps exactly the transactions
--            and revenue the J.Crew / Factory Mon Biz report should see
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'OVERALL TOTALS', 'RECONCILIATION',
 'Distinct transactions and total sale revenue under the business-review filters (Shipped / Demand, Identified buyers, timestamp FY >= 2024, inner join to DIM_PASSPORT_CUSTOMER and organization, product-category fan-out as in the model). The fact stores hash(transactionid), so a distinct count is equivalent.',
$$select 'ALL' as key, count(distinct t.transactionid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
left join (
    select p.id as productid, x.productcategoryid
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY p
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF x on x.productid = p.id
) pc on pc.productid = t.productid
where t.subtype in ('Shipped', 'Demand')$$,
$$select 'ALL' as key, count(distinct f.transaction_id) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f$$),

-- --------------------------------------------------------------------------
-- [2] BY FISCAL MONTH                                       (RECONCILIATION)
-- Compares : staging vs FCT_TRANSACTION_BUSINESS__JC, month by month
-- Key      : fiscal year-month, e.g. '2026-07' (from TRANSACTIONTIMESTAMPFK
--            in staging and TRANSACTION_DATE in the fact)
-- TTL_CUST : distinct customers in that month
-- DMD      : sale revenue in that month
-- Filters  : same as [1]
-- Fails if : any month differs by more than 5 customers or 5 revenue, or a
--            month exists on only one side
-- Why      : a missing or half-loaded month can hide inside the overall total
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'BY FISCAL MONTH', 'RECONCILIATION',
 'Distinct customers and sale revenue per fiscal year-month (key YYYY-MM) taken from the timestamp date, same filters as OVERALL TOTALS. Detects a missing or partially loaded month.',
$$select c.fiscal_year || '-' || lpad(c.fiscal_month, 2, '0') as key, count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
left join (
    select p.id as productid, x.productcategoryid
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY p
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF x on x.productid = p.id
) pc on pc.productid = t.productid
where t.subtype in ('Shipped', 'Demand')
group by 1$$,
$$select c.fiscal_year || '-' || lpad(c.fiscal_month, 2, '0') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = f.transaction_date
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] BY BRAND                 (RECONCILIATION, replaces legacy BY STORE ID)
-- Compares : J.Crew vs Factory split in staging vs FCT_TRANSACTION_BUSINESS__JC
-- Key      : 'JCrew' / 'Factory' / 'Madewell' (not expected) / 'Unknown'
--            (staging: ORGANIZATIONSUMMARY.LEVEL1NAME; fact: BRAND
--             1 JCrew / 2 Factory / 3 Madewell)
-- TTL_CUST : distinct customers in the brand
-- DMD      : sale revenue in the brand
-- Filters  : same as [1]
-- Note     : this fact has no store column, so brand is the finest
--            organization level that can be checked
-- Fails if : any brand differs by more than 5 customers or 5 revenue
-- Why      : J.Crew and Factory are reviewed separately in Mon Biz
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'BY BRAND', 'RECONCILIATION',
 'Distinct customers and sale revenue by brand (ORGANIZATIONSUMMARY.LEVEL1NAME vs fact BRAND 1 JCrew / 2 Factory / 3 Madewell). The fact has no organization column, so brand is the finest organization level. Expected: JCrew and Factory only.',
$$select coalesce(case os.level1name when 'JCrew' then 'JCrew' when 'Factory' then 'Factory' when 'Madewell' then 'Madewell' end, 'Unknown') as key,
    count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
left join (
    select p.id as productid, x.productcategoryid
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY p
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF x on x.productid = p.id
) pc on pc.productid = t.productid
where t.subtype in ('Shipped', 'Demand')
group by 1$$,
$$select coalesce(case f.brand when 1 then 'JCrew' when 2 then 'Factory' when 3 then 'Madewell' end, 'Unknown') as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f
group by 1$$),

-- --------------------------------------------------------------------------
-- [4] BY CHANNEL                   (RECONCILIATION, legacy check BY CHANNEL)
-- Compares : channel split in staging vs FCT_TRANSACTION_BUSINESS__JC
-- Key      : 'Physical' / 'Digital' / 'Other / Unknown'
--            (staging: ORGANIZATIONSUMMARY.TYPE; fact: CHANNEL
--             1 = Physical, 2 = Digital - the reverse of fct_transaction__jc)
-- TTL_CUST : distinct customers in the channel
-- DMD      : sale revenue in the channel
-- Filters  : same as [1]
-- Fails if : any channel differs by more than 5 customers or 5 revenue
-- Why      : proves the channel code in this fact is not swapped
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'BY CHANNEL', 'RECONCILIATION',
 'Distinct customers and sale revenue by organization type. The model codes CHANNEL as 1 = Physical, 2 = Digital (the reverse of fct_transaction__jc). Detects wrong channel coding.',
$$select coalesce(case os.type when 'Physical' then 'Physical' when 'Digital' then 'Digital' end, 'Other / Unknown') as key,
    count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
left join (
    select p.id as productid, x.productcategoryid
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY p
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF x on x.productid = p.id
) pc on pc.productid = t.productid
where t.subtype in ('Shipped', 'Demand')
group by 1$$,
$$select coalesce(case f.channel when 1 then 'Physical' when 2 then 'Digital' end, 'Other / Unknown') as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f
group by 1$$),

-- --------------------------------------------------------------------------
-- [5] BY PRICE TYPE                     (RECONCILIATION, legacy check BY FP)
-- Compares : price-type split in staging vs FCT_TRANSACTION_BUSINESS__JC
-- Key      : 'Full Price' / 'Promotion' / 'Markdown' / 'Unknown'
--            (staging: C_FPMDITEM F / P / M; fact: PRICE_TYPE 1 / 2 / 3,
--             anything else 0 = Unknown)
-- TTL_CUST : distinct customers buying at that price type
-- DMD      : sale revenue at that price type
-- Filters  : same as [1]
-- Fails if : any price type differs by more than 5 customers or 5 revenue
-- Why      : the Mon Biz price-set bitmask is built from this code, so a wrong
--            code breaks every price-set slice of the summary
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'BY PRICE TYPE', 'RECONCILIATION',
 'Distinct customers and sale revenue by price type. The model codes F / P / M as 1 / 2 / 3 and anything else as 0 (Unknown). Detects wrong price-type coding.',
$$select case t.c_fpmditem when 'F' then 'Full Price' when 'P' then 'Promotion' when 'M' then 'Markdown' else 'Unknown' end as key,
    count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
left join (
    select p.id as productid, x.productcategoryid
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY p
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF x on x.productid = p.id
) pc on pc.productid = t.productid
where t.subtype in ('Shipped', 'Demand')
group by 1$$,
$$select case f.price_type when 1 then 'Full Price' when 2 then 'Promotion' when 3 then 'Markdown' else 'Unknown' end as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f
group by 1$$),

-- --------------------------------------------------------------------------
-- [6] BY BRAND STATUS TYPE     (RECONCILIATION, legacy check BY STATUS TYPE)
-- Compares : brand-level customer status split in staging vs
--            FCT_TRANSACTION_BUSINESS__JC, for each status period
-- Key      : period:status, e.g. 'FM:New', 'FQ:Continuing', 'FY:Reactivated'
--            (staging: C_STATUSTYPEBRANDFM / FQ / FY;
--             fact: STATUS_TYPE_BRAND_FISCAL_MONTH / QUARTER / YEAR coded
--             1 New / 2 Continuing / 3 Reactivated)
-- TTL_CUST : distinct customers with that status in that period
-- DMD      : sale revenue with that status in that period
-- Filters  : same as [1]
-- Fails if : any key differs by more than 5 customers or 5 revenue
-- Why      : the monthly summary is split by the brand status codes
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'BY BRAND STATUS TYPE', 'RECONCILIATION',
 'Distinct customers and sale revenue by brand-level status type for each period (fiscal month, quarter, year). Keys like FM:New / FY:Reactivated; source columns C_STATUSTYPEBRANDFM / FQ / FY, coded 1 / 2 / 3 in STATUS_TYPE_BRAND_FISCAL_*.',
$$select v.period || ':' || coalesce(case v.period when 'FM' then b.c_statustypebrandfm when 'FQ' then b.c_statustypebrandfq else b.c_statustypebrandfy end, 'Unknown') as key,
    count(distinct b.mastercustomerid) as ttl_cust, round(sum(b.salerevenue), 0) as dmd
from (
    select t.mastercustomerid, t.salerevenue, t.c_statustypebrandfm, t.c_statustypebrandfq, t.c_statustypebrandfy
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
    inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
    inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
    inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
    left join (
        select p.id as productid, x.productcategoryid
        from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY p
        left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF x on x.productid = p.id
    ) pc on pc.productid = t.productid
    where t.subtype in ('Shipped', 'Demand')
) b
cross join (select column1 as period from values ('FM'), ('FQ'), ('FY')) v
group by 1$$,
$$select v.period || ':' || coalesce(case case v.period when 'FM' then f.status_type_brand_fiscal_month when 'FQ' then f.status_type_brand_fiscal_quarter else f.status_type_brand_fiscal_year end
        when 1 then 'New' when 2 then 'Continuing' when 3 then 'Reactivated' end, 'Unknown') as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f
cross join (select column1 as period from values ('FM'), ('FQ'), ('FY')) v
group by 1$$),

-- --------------------------------------------------------------------------
-- [7] BY JCFA STATUS TYPE                                   (RECONCILIATION)
-- Compares : combined J.Crew + Factory customer status split in staging vs
--            FCT_TRANSACTION_BUSINESS__JC, for each status period
-- Key      : period:status, e.g. 'FM:New', 'FQ:Continuing', 'FY:Reactivated'
--            (staging: C_STATUSTYPEFM / FQ / FY;
--             fact: STATUS_TYPE_JCFA_FISCAL_MONTH / QUARTER / YEAR coded
--             1 New / 2 Continuing / 3 Reactivated)
-- TTL_CUST : distinct customers with that status in that period
-- DMD      : sale revenue with that status in that period
-- Filters  : same as [1]
-- Fails if : any key differs by more than 5 customers or 5 revenue
-- Why      : catches the brand and JCFA status columns being swapped
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'BY JCFA STATUS TYPE', 'RECONCILIATION',
 'Distinct customers and sale revenue by combined JCFA status type for each period (fiscal month, quarter, year). Source columns C_STATUSTYPEFM / FQ / FY, coded 1 / 2 / 3 in STATUS_TYPE_JCFA_FISCAL_*. Detects brand / JCFA columns swapped.',
$$select v.period || ':' || coalesce(case v.period when 'FM' then b.c_statustypefm when 'FQ' then b.c_statustypefq else b.c_statustypefy end, 'Unknown') as key,
    count(distinct b.mastercustomerid) as ttl_cust, round(sum(b.salerevenue), 0) as dmd
from (
    select t.mastercustomerid, t.salerevenue, t.c_statustypefm, t.c_statustypefq, t.c_statustypefy
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
    inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
    inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
    inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
    left join (
        select p.id as productid, x.productcategoryid
        from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY p
        left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF x on x.productid = p.id
    ) pc on pc.productid = t.productid
    where t.subtype in ('Shipped', 'Demand')
) b
cross join (select column1 as period from values ('FM'), ('FQ'), ('FY')) v
group by 1$$,
$$select v.period || ':' || coalesce(case case v.period when 'FM' then f.status_type_jcfa_fiscal_month when 'FQ' then f.status_type_jcfa_fiscal_quarter else f.status_type_jcfa_fiscal_year end
        when 1 then 'New' when 2 then 'Continuing' when 3 then 'Reactivated' end, 'Unknown') as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f
cross join (select column1 as period from values ('FM'), ('FQ'), ('FY')) v
group by 1$$),

-- --------------------------------------------------------------------------
-- [8] MARGIN                                                (RECONCILIATION)
-- Compares : margin in staging vs the MARGIN column of
--            FCT_TRANSACTION_BUSINESS__JC
-- Key      : 'ALL' (one single row on each side)
-- TTL_CUST : distinct customers
-- DMD      : total margin = sale revenue - cost basis
-- Filters  : same as [1]
-- Fails if : customers or margin differ by more than 5
-- Why      : checks a measure other than revenue
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'MARGIN', 'RECONCILIATION',
 'Distinct customers (TTL_CUST) and total margin (DMD = sale revenue - cost basis, the model MARGIN column) for the full window.',
$$select 'ALL' as key, count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue - t.costbasis), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
left join (
    select p.id as productid, x.productcategoryid
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY p
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF x on x.productid = p.id
) pc on pc.productid = t.productid
where t.subtype in ('Shipped', 'Demand')$$,
$$select 'ALL' as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.margin), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f$$),

-- --------------------------------------------------------------------------
-- [9] LOYALTY KEY                                           (RECONCILIATION)
-- Compares : number of distinct (customer, transaction date) pairs in staging
--            vs the LOYALTY_KEY values in FCT_TRANSACTION_BUSINESS__JC
-- Key      : 'LOYALTY_KEY'
-- TTL_CUST : staging - distinct (customer key, date) pairs;
--            fact - distinct LOYALTY_KEY values
-- DMD      : staging - the same pair count; fact - the highest LOYALTY_KEY
-- Rule     : LOYALTY_KEY = dense_rank() over (customer key, date), so the
--            count and the maximum must both equal the pair count (no gaps);
--            customer key comes from DIM_PASSPORT_CUSTOMER, as in the model
-- Fails if : count or maximum differs from the pair count by more than 5
-- Why      : the monthly summary joins loyalty tiers on this key
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'LOYALTY KEY', 'RECONCILIATION',
 'LOYALTY_KEY is dense_rank() over (master customer key, transaction date): its distinct count (TTL_CUST) and its maximum (DMD) must both equal the number of distinct (customer key, date) pairs. Customer key taken from DIM_PASSPORT_CUSTOMER as in the model.',
$$select 'LOYALTY_KEY' as key, count(*) as ttl_cust, count(*) as dmd
from (
    select distinct ci.customer_id, t.transactiontimestampfk
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
    inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
    inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
    inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
    where t.subtype in ('Shipped', 'Demand')
)$$,
$$select 'LOYALTY_KEY' as key, count(distinct f.loyalty_key) as ttl_cust, max(f.loyalty_key) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f$$),

-- --------------------------------------------------------------------------
-- [10] DUPLICATE GRAIN                                           (INTEGRITY)
-- Compares : expected 0 vs number of duplicate row groups in the fact
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : groups of rows sharing the legacy GROUP BY grain, x 10
--            (customer key, transaction id, date, three brand and three JCFA
--             status types, brand, channel, price type, product id)
-- DMD      : not used (0)
-- Fails if : even one duplicate group exists (1 x 10 = 10 > 5)
-- Why      : duplicates double revenue and customers in the monthly summary
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'No two rows share the legacy GROUP BY grain (master customer key, transaction id, date, three brand and three JCFA status types, brand, channel, price type, product id). TTL_CUST = duplicated groups x 10; expected 0.',
$$select 'DUPLICATE_GRAIN' as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN' as key, count(*) * 10 as ttl_cust, 0 as dmd
from (
    select 1
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC
    group by master_customer_key, transaction_id, transaction_date, status_type_brand_fiscal_month, status_type_brand_fiscal_quarter,
        status_type_brand_fiscal_year, status_type_jcfa_fiscal_month, status_type_jcfa_fiscal_quarter, status_type_jcfa_fiscal_year,
        brand, channel, price_type, product_id
    having count(*) > 1
)$$),

-- --------------------------------------------------------------------------
-- [11] ORPHAN KEYS                                               (INTEGRITY)
-- Compares : expected 0 vs fact rows whose key has no match in its dimension
-- Keys     : ORPHAN_MASTER_CUSTOMER -> DIM_PASSPORT_CUSTOMER (CUSTOMER_ID)
--            ORPHAN_DATE            -> DIM_MARKETING_DATE
-- TTL_CUST : orphan rows for that key, x 10
-- DMD      : not used (0)
-- Note     : PRODUCT_ID is a hash of the category path with no dimension,
--            so it is not checked here
-- Fails if : any key has at least one orphan row
-- Why      : orphan rows drop out of reports that join to the dimension
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'ORPHAN KEYS', 'INTEGRITY',
 'Master customer key must exist in DIM_PASSPORT_CUSTOMER and transaction date in DIM_MARKETING_DATE. Product id is a category-path hash with no dimension. Each key = orphan rows x 10; expected 0.',
$$select key, 0 as ttl_cust, 0 as dmd from (values ('ORPHAN_MASTER_CUSTOMER'), ('ORPHAN_DATE')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(pc.customer_id is null) as orphan_master_customer,
        count_if(d.id is null) as orphan_date
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f
    left join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER pc on pc.customer_id = f.master_customer_key
    left join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE d on d.id = f.transaction_date
) x
unpivot (ttl_cust for key in (orphan_master_customer, orphan_date)) v$$),

-- --------------------------------------------------------------------------
-- [12] NULL AND DOMAIN                                           (INTEGRITY)
-- Compares : expected 0 vs rows breaking a column rule in the fact
-- Keys     : NULL_REQUIRED_COLUMNS  - customer key, transaction id, date,
--                                      product, revenue, margin and loyalty
--                                      key present
--            INVALID_BRAND          - brand must be 1 (JCrew) or 2 (Factory)
--            INVALID_CHANNEL        - channel must be 1 or 2
--            INVALID_PRICE_TYPE     - price type must be 0, 1, 2 or 3
--            INVALID_BRAND_STATUS   - all three brand status types must be
--                                      1, 2 or 3
--            INVALID_JCFA_STATUS    - all three JCFA status types must be
--                                      1, 2 or 3
-- TTL_CUST : violating rows for that rule, x 10
-- DMD      : not used (0)
-- Rules    : negative values are allowed (returns)
-- Fails if : any rule has at least one violating row
-- Why      : unexpected codes fall out of the summary slices
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'NULL AND DOMAIN', 'INTEGRITY',
 'Required columns not NULL; brand in (1, 2) (JCrew / Factory only); channel in (1, 2); price_type in (0, 1, 2, 3); all three brand status types and all three JCFA status types in (1, 2, 3). Negative values are allowed (returns). Each key = violations x 10; expected 0.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('NULL_REQUIRED_COLUMNS'), ('INVALID_BRAND'), ('INVALID_CHANNEL'), ('INVALID_PRICE_TYPE'), ('INVALID_BRAND_STATUS'), ('INVALID_JCFA_STATUS')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.master_customer_key is null or f.transaction_id is null or f.transaction_date is null
            or f.product_id is null or f.sale_revenue is null or f.margin is null or f.loyalty_key is null) as null_required_columns,
        count_if(f.brand is null or f.brand not in (1, 2)) as invalid_brand,
        count_if(f.channel is null or f.channel not in (1, 2)) as invalid_channel,
        count_if(f.price_type is null or f.price_type not in (0, 1, 2, 3)) as invalid_price_type,
        count_if(f.status_type_brand_fiscal_month is null or f.status_type_brand_fiscal_month not in (1, 2, 3)
            or f.status_type_brand_fiscal_quarter is null or f.status_type_brand_fiscal_quarter not in (1, 2, 3)
            or f.status_type_brand_fiscal_year is null or f.status_type_brand_fiscal_year not in (1, 2, 3)) as invalid_brand_status,
        count_if(f.status_type_jcfa_fiscal_month is null or f.status_type_jcfa_fiscal_month not in (1, 2, 3)
            or f.status_type_jcfa_fiscal_quarter is null or f.status_type_jcfa_fiscal_quarter not in (1, 2, 3)
            or f.status_type_jcfa_fiscal_year is null or f.status_type_jcfa_fiscal_year not in (1, 2, 3)) as invalid_jcfa_status
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f
) x
unpivot (ttl_cust for key in (null_required_columns, invalid_brand, invalid_channel, invalid_price_type,
    invalid_brand_status, invalid_jcfa_status)) v$$),

-- --------------------------------------------------------------------------
-- [13] FRESHNESS                                                 (FRESHNESS)
-- Compares : latest transaction date in staging vs latest TRANSACTION_DATE
--            in FCT_TRANSACTION_BUSINESS__JC
-- Key      : 'MAX_TRANSACTION_DATE'
-- TTL_CUST : that date as days since 2000-01-01, x 10
-- DMD      : not used (0)
-- Filters  : same business filters as [1]; the model has no upper date bound,
--            so today counts
-- Fails if : the fact is 1 day or more behind staging (1 x 10 = 10 > 5)
-- Why      : shows the fact was refreshed with the latest data
-- --------------------------------------------------------------------------
('fct_transaction_business__jc', 'JC', 'FRESHNESS', 'FRESHNESS',
 'Latest TRANSACTIONTIMESTAMPFK in staging (business filters) equals the latest TRANSACTION_DATE in the fact. TTL_CUST = days since 2000-01-01 x 10, so a lag of 1 day or more fails. The model has no upper date bound, so today counts.',
$$select 'MAX_TRANSACTION_DATE' as key, datediff('day', '2000-01-01'::date, to_date(max(t.transactiontimestampfk)::varchar, 'YYYYMMDD')) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = t.transactiontimestampfk and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER ci on ci.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid and cs.buyeridentification = 'Identified'
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
where t.subtype in ('Shipped', 'Demand')$$,
$$select 'MAX_TRANSACTION_DATE' as key, datediff('day', '2000-01-01'::date, to_date(max(f.transaction_date)::varchar, 'YYYYMMDD')) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC f$$);
