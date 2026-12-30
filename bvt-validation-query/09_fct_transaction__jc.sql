/*
================================================================================
 BVT - J.Crew / Factory | File 09: fct_transaction__jc (14 checks)
--------------------------------------------------------------------------------
 Business rules mirrored from the model (staging side):
   - fiscal year of the transaction timestamp date >= 2024 (the JC model has no
     separate fiscal-year filter on the transaction date)
   - transaction date before today (to_date(transactiondate) < current_date)
   - inner join to STG_CDP_JC__CUSTOMERSUMMARY (legacy drives from it)
   - inner join to DIM_MASTER_CUSTOMER_KEY with source = 2 (J.Crew / Factory)
   - line must have a SOURCETRANSACTIONITEMNUMBER (inner join to the promo
     allocation)
   - no subtype / buyer filter (the model does not apply them)
   - customer-only rows (transaction_id is NULL) excluded except in check 10;
     they carry NULL promo / channel keys (not 0 as Madewell)
   - sale revenue is split across promo messages and the shares add back to the
     line value, so staging sums SALEREVENUE directly
   - brand = LEVEL1CODE JC (JCrew) / FA (Factory) of the store
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] OVERALL TOTALS                                        (RECONCILIATION)
-- Compares : CDP staging transactions (STG_CDP_JC__TRANSACTIONSUMMARY)
--            vs the fact table FCT_TRANSACTION__JC
-- Key      : 'ALL' (one single row on each side)
-- TTL_CUST : number of distinct transactions
-- DMD      : total sale revenue, rounded to whole currency
-- Filters  : staging - timestamp date in fiscal year >= 2024, transaction
--            date before today, customer in STG_CDP_JC__CUSTOMERSUMMARY and
--            in DIM_MASTER_CUSTOMER_KEY (source 2 = J.Crew / Factory), line
--            has a SOURCETRANSACTIONITEMNUMBER; fact - transaction rows only
--            (customer-only rows with NULL transaction_id are left out)
-- Fails if : the two sides differ by more than 5 transactions or 5 revenue
-- Why      : catches transactions dropped or duplicated by the model (product
--            category / zip-DMA fan-out, promo split), and today's partial day
--            leaking in
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'OVERALL TOTALS', 'RECONCILIATION',
 'Distinct transactions and total sale revenue for the full fact window (timestamp FY >= 2024, transaction date before today, customer in CUSTOMERSUMMARY and in DIM_MASTER_CUSTOMER_KEY source 2). Customer-only rows are excluded.',
$$select 'ALL' as key, count(distinct t.transactionid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()$$,
$$select 'ALL' as key, count(distinct f.transaction_id) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
where f.transaction_id is not null$$),

-- --------------------------------------------------------------------------
-- [2] BY FISCAL MONTH                                       (RECONCILIATION)
-- Compares : CDP staging transactions vs FCT_TRANSACTION__JC, month by month
-- Key      : fiscal year-month, e.g. '2026-07'
--            (staging: month of TRANSACTIONDATE; fact: month of
--            TRANSACTION_DATE through INT_CALENDAR__ENRICHED)
-- TTL_CUST : distinct customers in that month
-- DMD      : sale revenue in that month
-- Filters  : same as [1] (the window is driven by the timestamp, the month
--            by the transaction date, exactly as the model)
-- Fails if : any month differs by more than 5 customers or 5 revenue, or a
--            month exists on only one side
-- Why      : a missing or half-loaded month can hide inside the overall total
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'BY FISCAL MONTH', 'RECONCILIATION',
 'Distinct customers and sale revenue per fiscal year-month (key YYYY-MM) of the transaction date, same window and filters as OVERALL TOTALS. Detects a missing or partially loaded month.',
$$select m.fiscal_year || '-' || lpad(m.fiscal_month, 2, '0') as key, count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED m on m.date = to_date(t.transactiondate)
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()
group by 1$$,
$$select c.fiscal_year || '-' || lpad(c.fiscal_month, 2, '0') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = f.transaction_date
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] BY BRAND                                              (RECONCILIATION)
-- Compares : J.Crew vs Factory split in staging vs FCT_TRANSACTION__JC
-- Key      : 'JCrew' / 'Factory' / 'Other / Unknown'
--            (both sides: ORGANIZATIONSUMMARY.LEVEL1CODE JC / FA of the
--             store; the fact has no brand column, so ORGANIZATION_ID is
--             joined back to STG_CDP_JC__ORGANIZATIONSUMMARY)
-- TTL_CUST : distinct customers in the brand
-- DMD      : sale revenue in the brand
-- Filters  : same as [1]
-- Fails if : any brand differs by more than 5 customers or 5 revenue
-- Why      : J.Crew and Factory are reported separately; a brand-level loss is
--            invisible in the combined total
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'BY BRAND', 'RECONCILIATION',
 'Distinct customers and sale revenue by brand: LEVEL1CODE JC = JCrew, FA = Factory of the store (ORGANIZATIONSUMMARY). The fact has no brand column, so ORGANIZATION_ID is joined back to the same organization view. Detects a brand-level loss.',
$$select coalesce(case os.level1code when 'JC' then 'JCrew' when 'FA' then 'Factory' end, 'Other / Unknown') as key,
    count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()
group by 1$$,
$$select coalesce(case os.level1code when 'JC' then 'JCrew' when 'FA' then 'Factory' end, 'Other / Unknown') as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = f.organization_id
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [4] BY CHANNEL                   (RECONCILIATION, legacy check BY CHANNEL)
-- Compares : channel split in staging vs channel split in FCT_TRANSACTION__JC
-- Key      : 'Digital' / 'Physical' / 'Other / Unknown'
--            (staging: ORGANIZATIONSUMMARY.TYPE of the store;
--             fact: CHANNEL_FLAG 1 = Digital, 2 = Physical)
-- TTL_CUST : distinct customers in the channel
-- DMD      : sale revenue in the channel
-- Filters  : same as [1]
-- Fails if : any channel differs by more than 5 customers or 5 revenue
-- Why      : proves the model maps every store to the right channel
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'BY CHANNEL', 'RECONCILIATION',
 'Distinct customers and sale revenue by channel. Staging uses ORGANIZATIONSUMMARY.TYPE (Digital / Physical); the fact uses CHANNEL_FLAG (1 = Digital, 2 = Physical, NULL = Other / Unknown). Detects wrong channel mapping.',
$$select coalesce(case os.type when 'Digital' then 'Digital' when 'Physical' then 'Physical' end, 'Other / Unknown') as key,
    count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY os on os.id = t.organizationid
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()
group by 1$$,
$$select coalesce(case f.channel_flag when 1 then 'Digital' when 2 then 'Physical' end, 'Other / Unknown') as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [5] BY PRICE TYPE                     (RECONCILIATION, legacy check BY FP)
-- Compares : price-type split in staging vs FCT_TRANSACTION__JC
-- Key      : 'Full Price' / 'Promotion' / 'Markdown' / 'Unknown'
--            (staging: C_FPMDITEM F / P / M, mapped the same way as the
--             model; fact: PRICE_TYPE)
-- TTL_CUST : distinct customers buying at that price type
-- DMD      : sale revenue at that price type
-- Filters  : same as [1]
-- Fails if : any price type differs by more than 5 customers or 5 revenue
-- Why      : proves the full price / promo / markdown mapping is correct
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'BY PRICE TYPE', 'RECONCILIATION',
 'Distinct customers and sale revenue by price type. Staging maps C_FPMDITEM F / P / M to Full Price / Promotion / Markdown, anything else to Unknown, exactly as the model. Detects wrong price-type mapping.',
$$select coalesce(case t.c_fpmditem when 'F' then 'Full Price' when 'P' then 'Promotion' when 'M' then 'Markdown' end, 'Unknown') as key,
    count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()
group by 1$$,
$$select coalesce(f.price_type, 'Unknown') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [6] BY STORE ID                 (RECONCILIATION, legacy check BY STORE ID)
-- Compares : store-level totals in staging vs FCT_TRANSACTION__JC
-- Key      : organization id of the store (staging ORGANIZATIONID,
--            fact ORGANIZATION_ID)
-- TTL_CUST : distinct customers at the store
-- DMD      : sale revenue at the store
-- Filters  : same as [1]
-- Fails if : any store differs by more than 5 customers or 5 revenue, or a
--            store exists on only one side
-- Why      : catches a store that is missing, merged or assigned the wrong
--            transactions
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'BY STORE ID', 'RECONCILIATION',
 'Distinct customers and sale revenue per organization id (store). Detects a store that is missing, merged or mis-assigned in the fact.',
$$select coalesce(t.organizationid, 'Unknown') as key, count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()
group by 1$$,
$$select coalesce(f.organization_id, 'Unknown') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [7] BY STATUS TYPE           (RECONCILIATION, legacy check BY STATUS TYPE)
-- Compares : brand-level customer status split in staging vs
--            FCT_TRANSACTION__JC
-- Key      : 'New' / 'Continuing' / 'Reactivated' / 'Unknown'
--            (staging: C_STATUSTYPEBRAND, as the legacy PASSPORT check;
--             fact: HASH_KEY_STATUS_TYPE_BRAND decoded through
--             DIM_TRANSACTION_STATUS_TYPE, which holds the brand-level
--             C_STATUSTYPEBRAND* combinations for J.Crew / Factory)
-- TTL_CUST : distinct customers with that status
-- DMD      : sale revenue with that status
-- Filters  : same as [1]
-- Fails if : any status differs by more than 5 customers or 5 revenue
-- Why      : proves the brand status hash in the fact points to the right
--            status
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'BY STATUS TYPE', 'RECONCILIATION',
 'Distinct customers and sale revenue by brand-level status type (C_STATUSTYPEBRAND: New / Continuing / Reactivated). The fact carries HASH_KEY_STATUS_TYPE_BRAND, decoded through DIM_TRANSACTION_STATUS_TYPE (legacy ''''Transaction - Status Type Final'''').',
$$select coalesce(t.c_statustypebrand, 'Unknown') as key, count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()
group by 1$$,
$$select coalesce(st.status_type, 'Unknown') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_STATUS_TYPE st on st.hashkey_statustype = f.hash_key_status_type_brand
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [8] UNITS AND MARGIN                                      (RECONCILIATION)
-- Compares : units and margin in staging vs FCT_TRANSACTION__JC
-- Key      : 'ALL' (one single row on each side)
-- TTL_CUST : total units (sum of QUANTITY)
-- DMD      : gross margin = sale revenue - cost basis
-- Filters  : same as [1]
-- Fails if : units or margin differ by more than 5
-- Why      : checks measures other than revenue; the model splits quantity
--            and cost across promo messages, so the shares must add back to
--            the original line values (the fact total is rounded because
--            quantity is fractional on promo rows)
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'UNITS AND MARGIN', 'RECONCILIATION',
 'Total units (TTL_CUST = sum of quantity) and gross margin (DMD = sale revenue - cost basis). Promo allocation splits quantity and cost across promo messages; the fact total is rounded because quantity is fractional on promo rows.',
$$select 'ALL' as key, sum(t.quantity) as ttl_cust, round(sum(t.salerevenue - t.costbasis), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()$$,
$$select 'ALL' as key, round(sum(f.quantity), 0) as ttl_cust, round(sum(f.sale_revenue - f.cost_basis), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
where f.transaction_id is not null$$),

-- --------------------------------------------------------------------------
-- [9] BY JCCC FLAG                                          (RECONCILIATION)
-- Compares : J.Crew credit card split recomputed from staging vs
--            FCT_TRANSACTION__JC
-- Key      : 'JCCC_<customer flag>_TENDER_<tender flag>', i.e.
--            JCCC_0_TENDER_0 (not a cardholder), JCCC_1_TENDER_1 (paid with
--            the card), JCCC_1_TENDER_2 (cardholder who paid otherwise)
--            (staging: PLCC / co-brand flag, sign-up and close dates from
--             CUSTOMERSUMMARY against the transaction date, and line
--             C_PLCCFLAG 1 / 3 or C_COBRANDFLAG 1, same rule as the model;
--             fact: JCCC_CUSTOMER_FLAG and JCCC_TENDER_FLAG)
-- TTL_CUST : distinct customers in the combination
-- DMD      : sale revenue in the combination
-- Filters  : same as [1]
-- Fails if : any combination differs by more than 5 customers or 5 revenue,
--            or an impossible combination (JCCC_0 with tender 1 / 2) appears
-- Why      : JCCC flags drive the credit-card penetration reporting and are
--            built from date logic that is easy to break
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'BY JCCC FLAG', 'RECONCILIATION',
 'Distinct customers and sale revenue by JCCC_CUSTOMER_FLAG x JCCC_TENDER_FLAG. Staging recomputes the model rule: cardholder on the transaction date (PLCC or co-brand flag Y, signed up on/before and not closed before the date; close dates 9999-01-01 / 1900-01-01 mean open), tender 1 when the line C_PLCCFLAG is 1 / 3 or C_COBRANDFLAG is 1, else 2; non-cardholders 0.',
$$select 'JCCC_' || b.jccc_customer_flag || '_TENDER_' || case when b.jccc_customer_flag = 1 and (b.c_plccflag in ('1', '3') or b.c_cobrandflag = '1') then 1
        when b.jccc_customer_flag = 1 then 2 else 0 end as key,
    count(distinct b.mastercustomerid) as ttl_cust, round(sum(b.salerevenue), 0) as dmd
from (
    select t.mastercustomerid, t.salerevenue, t.c_plccflag, t.c_cobrandflag,
        case
            when (
                (cs.c_plccflag = 'Y'
                    and date(cs.c_plccsignupdate) <= date(t.transactiondate)
                    and (cs.c_plccclosedate is null
                        or date(cs.c_plccclosedate) in ('9999-01-01', '1900-01-01')
                        or date(t.transactiondate) < date(cs.c_plccclosedate)))
                or (cs.c_cobrandflag = 'Y'
                    and date(cs.c_cobrandsignupdate) <= date(t.transactiondate)
                    and (cs.c_cobrandclosedate is null
                        or date(cs.c_cobrandclosedate) in ('9999-01-01')
                        or date(t.transactiondate) < date(cs.c_cobrandclosedate)))
            ) then 1 else 0 end as jccc_customer_flag
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
    inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
    inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
    where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()
) b
group by 1$$,
$$select 'JCCC_' || coalesce(f.jccc_customer_flag::varchar, 'NULL') || '_TENDER_' || coalesce(f.jccc_tender_flag::varchar, 'NULL') as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [10] CUSTOMER ONLY ROWS                                   (RECONCILIATION)
-- Compares : new loyalty members with no transactions, recomputed from
--            staging, vs the customer-only rows in FCT_TRANSACTION__JC
--            (rows where TRANSACTION_ID is NULL)
-- Key      : 'CUSTOMER_ONLY'
-- TTL_CUST : number of such members
-- DMD      : how many of them signed up online (Ecomm channel)
-- Filters  : staging - customer in CUSTOMERSUMMARY and DIM_MASTER_CUSTOMER_KEY
--            (source 2), bot-filtered sign-up date id >= '20240202'
--            (INT_CUSTOMER_LOYALTY_SIGNUPS_JC__DEDUPLICATED, the JC cutoff
--            var), and NO transaction with a timestamp in fiscal year >= 2024
--            dated before today
-- Fails if : the member count or the online count differs by more than 5
-- Why      : these special rows feed loyalty sign-up reporting and are built
--            by a separate branch of the model
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'CUSTOMER ONLY ROWS', 'RECONCILIATION',
 'Customer-only rows: loyalty members with a bot-filtered sign-up date id >= 20240202 and no transaction with a FY >= 2024 timestamp dated before today. TTL_CUST = members, DMD = members whose sign-up channel is Ecomm (loyalty_signup_channel = 1).',
$$select 'CUSTOMER_ONLY' as key, count(distinct k.customer_id) as ttl_cust,
    count(distinct iff(ls.loyalty_signup_channel = 'Ecomm', k.customer_id, null)) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CUSTOMER_LOYALTY_SIGNUPS_JC__DEDUPLICATED ls on ls.mastercustomerid = cs.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = cs.mastercustomerid and k.source = 2
where ls.loyalty_signup_date_id >= '20240202'
  and not exists (
    select 1 from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY ts
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED cal on cal.date = to_date(ts.transactiontimestamp)
    where cal.fiscal_year >= 2024 and to_date(ts.transactiondate) < current_date() and ts.mastercustomerid = cs.mastercustomerid)$$,
$$select 'CUSTOMER_ONLY' as key, count(*) as ttl_cust, sum(iff(f.loyalty_signup_channel = 1, 1, 0)) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
where f.transaction_id is null$$),

-- --------------------------------------------------------------------------
-- [11] DUPLICATE GRAIN                                           (INTEGRITY)
-- Compares : expected 0 vs number of duplicate row groups in the fact
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : groups of rows that share every non-measure column, x 10
--            (grain = transaction x product x promo x price type x line
--             attributes, plus one row per customer-only member)
-- DMD      : not used (0)
-- Note     : the model ends with UNION (distinct), so fully identical rows
--            cannot exist; a duplicate here means two rows with the same
--            grain but different measures
-- Fails if : even one duplicate group exists (1 x 10 = 10 > 5)
-- Why      : duplicate rows double revenue and customer counts in reports
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'No two fact rows share all non-measure columns (transaction x product x promo x price type x line attributes incl. GA4 session ids and JCCC flags, plus one row per customer-only member). TTL_CUST = duplicated groups x 10; expected 0.',
$$select 'DUPLICATE_GRAIN' as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN' as key, count(*) * 10 as ttl_cust, 0 as dmd
from (
    select 1
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC
    group by promo_id, loyalty_key, transaction_date, organization_id, product_id, transaction_id, price_type,
        master_customer_key, is_jcrew, is_factory, hash_key_status_type, hash_key_status_type_brand, hash_key_status_type_all,
        hash_key_jcc, hash_key_loyalty, hash_key_transaction_attributes, channel_key, hash_key_loyalty_tier, geo_id, channel_id,
        device_id, session_flag, reward_flag, employee_status_at_transaction, buyer_flag, loyaltysignupdate,
        min_loyalty_signup_date, max_loyalty_signup_date, c_loyaltyflag, loyalty_signup_channel, channel_flag,
        email_capture_flag, hash_key_payment, hash_key_geography, jccc_customer_flag, jccc_tender_flag
    having count(*) > 1
)$$),

-- --------------------------------------------------------------------------
-- [12] ORPHAN KEYS                                               (INTEGRITY)
-- Compares : expected 0 vs fact rows whose key has no match in its dimension
-- Keys     : ORPHAN_MASTER_CUSTOMER  -> DIM_MASTER_CUSTOMER_KEY (source 2)
--            ORPHAN_PRODUCT          -> DIM_MARKETING_PRODUCT
--            ORPHAN_ORGANIZATION     -> DIM_ORGANIZATION (store_id)
--            ORPHAN_PROMO            -> DIM_PROMO
--            ORPHAN_CHANNEL          -> DIM_GA_CHANNEL
--            ORPHAN_DATE             -> DIM_MARKETING_DATE
--            ORPHAN_STATUS_TYPE      -> DIM_TRANSACTION_STATUS_TYPE_BRAND
--                                       (HASH_KEY_STATUS_TYPE)
--            ORPHAN_STATUS_TYPE_BRAND -> DIM_TRANSACTION_STATUS_TYPE
--                                       (HASH_KEY_STATUS_TYPE_BRAND)
--            ORPHAN_STATUS_TYPE_ALL  -> DIM_TRANSACTION_STATUS_TYPE_ALL
--            ORPHAN_TRANSACTION_ATTRIBUTES -> DIM_TRANSACTION_ATTRIBUTES
--            ORPHAN_JCC              -> DIM_TRANSACTION_JCCC
--            ORPHAN_GA4_GEOGRAPHY    -> DIM_GA4_GEOGRAPHY (GEO_ID)
--            ORPHAN_GA4_CHANNEL      -> DIM_GA4_CHANNEL (CHANNEL_ID)
--            ORPHAN_GA4_DEVICE       -> DIM_GA4_DEVICE (DEVICE_ID)
-- TTL_CUST : orphan rows for that key, x 10
-- DMD      : not used (0)
-- Rules    : customer-only rows are only checked for the customer key (they
--            have no transaction keys); NULL promo is valid (no promo or no
--            DIM_PROMO match, as in the legacy procedure); NULL GA4 ids are
--            valid (transaction without a GA4 session)
-- Fails if : any key has at least one orphan row
-- Why      : orphan rows disappear from reports that join to the dimension
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'ORPHAN KEYS', 'INTEGRITY',
 'Fact rows whose foreign key has no match in its dimension: master customer key (source 2), product, organization (store_id), promo, GA channel, date, the three status-type hashes, transaction-attributes hash, JCCC hash, and GA4 geography / channel / device ids. Customer-only rows, NULL promo and NULL GA4 ids are exempt. Each key = orphan rows x 10; expected 0.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('ORPHAN_MASTER_CUSTOMER'), ('ORPHAN_PRODUCT'), ('ORPHAN_ORGANIZATION'), ('ORPHAN_PROMO'), ('ORPHAN_CHANNEL'), ('ORPHAN_DATE'), ('ORPHAN_STATUS_TYPE'), ('ORPHAN_STATUS_TYPE_BRAND'), ('ORPHAN_STATUS_TYPE_ALL'), ('ORPHAN_TRANSACTION_ATTRIBUTES'), ('ORPHAN_JCC'), ('ORPHAN_GA4_GEOGRAPHY'), ('ORPHAN_GA4_CHANNEL'), ('ORPHAN_GA4_DEVICE')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(k.customer_id is null) as orphan_master_customer,
        count_if(f.transaction_id is not null and p.id is null) as orphan_product,
        count_if(f.transaction_id is not null and o.store_id is null) as orphan_organization,
        count_if(f.promo_id is not null and dp.id is null) as orphan_promo,
        count_if(f.transaction_id is not null and ga.id is null) as orphan_channel,
        count_if(f.transaction_id is not null and d.id is null) as orphan_date,
        count_if(f.transaction_id is not null and sb.hash_key_status_type is null) as orphan_status_type,
        count_if(f.transaction_id is not null and st.hashkey_statustype is null) as orphan_status_type_brand,
        count_if(f.transaction_id is not null and sa.hashkey_statustypeall is null) as orphan_status_type_all,
        count_if(f.transaction_id is not null and ta.hashkey_transaction_attributes is null) as orphan_transaction_attributes,
        count_if(f.transaction_id is not null and jc.hashkey_jcc is null) as orphan_jcc,
        count_if(f.geo_id is not null and gg.id is null) as orphan_ga4_geography,
        count_if(f.channel_id is not null and gc.id is null) as orphan_ga4_channel,
        count_if(f.device_id is not null and gd.id is null) as orphan_ga4_device
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
    left join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.customer_id = f.master_customer_key and k.source = 2
    left join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_PRODUCT p on p.id = f.product_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION o on o.store_id = f.organization_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_PROMO dp on dp.id = f.promo_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_GA_CHANNEL ga on ga.id = f.channel_key
    left join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE d on d.id = f.transaction_date
    left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_STATUS_TYPE_BRAND sb on sb.hash_key_status_type = f.hash_key_status_type
    left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_STATUS_TYPE st on st.hashkey_statustype = f.hash_key_status_type_brand
    left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_STATUS_TYPE_ALL sa on sa.hashkey_statustypeall = f.hash_key_status_type_all
    left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_ATTRIBUTES ta on ta.hashkey_transaction_attributes = f.hash_key_transaction_attributes
    left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_JCCC jc on jc.hashkey_jcc = f.hash_key_jcc
    left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_GEOGRAPHY gg on gg.id = f.geo_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_CHANNEL gc on gc.id = f.channel_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_DEVICE gd on gd.id = f.device_id
) x
unpivot (ttl_cust for key in (orphan_master_customer, orphan_product, orphan_organization, orphan_promo, orphan_channel, orphan_date, orphan_status_type,
    orphan_status_type_brand, orphan_status_type_all, orphan_transaction_attributes, orphan_jcc, orphan_ga4_geography, orphan_ga4_channel, orphan_ga4_device)) v$$),

-- --------------------------------------------------------------------------
-- [13] NULL AND DOMAIN                                           (INTEGRITY)
-- Compares : expected 0 vs rows breaking a column rule in the fact
-- Keys     : NULL_MASTER_CUSTOMER_KEY   - customer key is never NULL
--            NULL_TXN_REQUIRED_COLUMNS  - date, store, product, loyalty key,
--                                         channel, status / attribute hashes,
--                                         reward, channel, session and JCCC
--                                         flags present
--            INVALID_PRICE_TYPE         - only Full Price / Promotion / Markdown
--            INVALID_JCCC_FLAGS         - customer flag in (0, 1), tender flag in
--                                         (0, 1, 2), tender 1 / 2 only for
--                                         cardholders and 0 only for
--                                         non-cardholders
--            INVALID_SESSION_FLAG       - session flag in (0, 1); rows without
--                                         a session carry no GA4 geo / channel /
--                                         device id
--            CUSTOMER_ONLY_BAD_DEFAULTS - customer-only rows have NULL promo,
--                                         NULL channel key, NULL JCCC flags,
--                                         NULL GA4 ids, buyer flag 0, no date
--                                         and no revenue (J.Crew procedure
--                                         emits NULL, not 0 as Madewell)
--            NULL_TXN_MEASURES          - revenue, quantity and cost present
-- TTL_CUST : violating rows for that rule, x 10
-- DMD      : not used (0)
-- Rules    : negative quantity is allowed (returns)
-- Fails if : any rule has at least one violating row
-- Why      : blank or unexpected values break filters and totals in reports
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'NULL AND DOMAIN', 'INTEGRITY',
 'Master customer key never NULL; required columns on transaction rows not NULL; price_type in (Full Price, Promotion, Markdown); JCCC customer flag in (0, 1) and tender flag in (0, 1, 2) consistent with it; session flag in (0, 1) and no GA4 ids without a session; customer-only rows carry the J.Crew defaults (NULL promo / channel key / JCCC flags / GA4 ids, buyer flag 0, no date, no revenue); revenue, quantity and cost present. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('NULL_MASTER_CUSTOMER_KEY'), ('NULL_TXN_REQUIRED_COLUMNS'), ('INVALID_PRICE_TYPE'), ('INVALID_JCCC_FLAGS'), ('INVALID_SESSION_FLAG'), ('CUSTOMER_ONLY_BAD_DEFAULTS'), ('NULL_TXN_MEASURES')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.master_customer_key is null) as null_master_customer_key,
        count_if(f.transaction_id is not null and (f.transaction_date is null or f.organization_id is null
            or f.product_id is null or f.loyalty_key is null or f.channel_key is null or f.hash_key_status_type_brand is null
            or f.hash_key_transaction_attributes is null or f.reward_flag is null or f.channel_flag is null
            or f.session_flag is null or f.jccc_customer_flag is null or f.jccc_tender_flag is null)) as null_txn_required_columns,
        count_if(f.transaction_id is not null and (f.price_type is null or f.price_type not in ('Full Price', 'Promotion', 'Markdown'))) as invalid_price_type,
        count_if(f.transaction_id is not null and (f.jccc_customer_flag not in (0, 1) or f.jccc_tender_flag not in (0, 1, 2)
            or (f.jccc_customer_flag = 1 and f.jccc_tender_flag = 0) or (f.jccc_customer_flag = 0 and f.jccc_tender_flag <> 0))) as invalid_jccc_flags,
        count_if(f.transaction_id is not null and (f.session_flag not in (0, 1)
            or (f.session_flag = 0 and (f.geo_id is not null or f.channel_id is not null or f.device_id is not null)))) as invalid_session_flag,
        count_if(f.transaction_id is null and (f.promo_id is not null or f.channel_key is not null or f.transaction_date is not null
            or f.sale_revenue is not null or f.buyer_flag <> 0 or f.jccc_customer_flag is not null or f.jccc_tender_flag is not null
            or f.geo_id is not null or f.channel_id is not null or f.device_id is not null)) as customer_only_bad_defaults,
        count_if(f.transaction_id is not null and (f.sale_revenue is null or f.quantity is null or f.cost_basis is null)) as null_txn_measures
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
) x
unpivot (ttl_cust for key in (null_master_customer_key, null_txn_required_columns, invalid_price_type, invalid_jccc_flags,
    invalid_session_flag, customer_only_bad_defaults, null_txn_measures)) v$$),

-- --------------------------------------------------------------------------
-- [14] FRESHNESS                                                 (FRESHNESS)
-- Compares : latest transaction date in staging vs latest transaction date
--            in FCT_TRANSACTION__JC
-- Key      : 'MAX_TRANSACTION_DATE'
-- TTL_CUST : that date as days since 2000-01-01, x 10
-- DMD      : not used (0)
-- Filters  : same as [1]; the model excludes today (transaction date before
--            current_date), so the expected maximum is yesterday or earlier
-- Fails if : the fact is 1 day or more behind staging (1 x 10 = 10 > 5)
-- Why      : shows the fact was refreshed with the latest data
-- --------------------------------------------------------------------------
('fct_transaction__jc', 'JC', 'FRESHNESS', 'FRESHNESS',
 'Latest transaction date in the fact equals the latest eligible transaction date in staging (same filters as OVERALL TOTALS). TTL_CUST = days since 2000-01-01 x 10, so a lag of 1 day or more fails. The model excludes today, so the staging side does too.',
$$select 'MAX_TRANSACTION_DATE' as key, datediff('day', '2000-01-01'::date, max(to_date(t.transactiondate))) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = to_date(t.transactiontimestamp) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY cs on cs.mastercustomerid = t.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 2
where t.transactionid is not null and t.sourcetransactionitemnumber is not null and to_date(t.transactiondate) < current_date()$$,
$$select 'MAX_TRANSACTION_DATE' as key, datediff('day', '2000-01-01'::date, max(to_date(f.transaction_date::varchar, 'YYYYMMDD'))) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC f
where f.transaction_id is not null$$);
