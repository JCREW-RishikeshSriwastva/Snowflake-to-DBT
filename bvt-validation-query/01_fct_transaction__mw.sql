/*
================================================================================
 BVT - Madewell | File 01: fct_transaction__mw (12 checks)
--------------------------------------------------------------------------------
 Business rules mirrored from the model (staging side):
   - fiscal year of the transaction date >= 2024
   - fiscal year of the transaction timestamp date >= 2023
   - inner join to DIM_MASTER_CUSTOMER_KEY with source = 1 (Madewell)
   - no subtype / buyer filter (the model does not apply them)
   - customer-only rows (transaction_id is NULL) excluded except in check 8
   - sale revenue is split across promo messages and the shares add back to the
     line value, so staging sums SALEREVENUE directly
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] OVERALL TOTALS                                        (RECONCILIATION)
-- Compares : CDP staging transactions (STG_CDP_MW__TRANSACTIONSUMMARY)
--            vs the fact table FCT_TRANSACTION__MW
-- Key      : 'ALL' (one single row on each side)
-- TTL_CUST : number of distinct transactions
-- DMD      : total sale revenue, rounded to whole currency
-- Filters  : staging - transaction date in fiscal year >= 2024, timestamp in
--            fiscal year >= 2023, customer exists in DIM_MASTER_CUSTOMER_KEY
--            (source 1 = Madewell); fact - transaction rows only
--            (customer-only rows with NULL transaction_id are left out)
-- Fails if : the two sides differ by more than 5 transactions or 5 revenue
-- Why      : catches transactions dropped or duplicated by the model, and
--            revenue lost or inflated when it is split across promo messages
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'OVERALL TOTALS', 'RECONCILIATION',
 'Distinct transactions and total sale revenue for the full fact window (transaction date FY >= 2024, timestamp FY >= 2023, Madewell master customer key). Customer-only rows are excluded.',
$$select 'ALL' as key, count(distinct t.transactionid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = date(t.transactiondate) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c2 on c2.date = to_date(t.transactiontimestamp) and c2.fiscal_year >= 2023
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 1
where t.transactionid is not null$$,
$$select 'ALL' as key, count(distinct f.transaction_id) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
where f.transaction_id is not null$$),

-- --------------------------------------------------------------------------
-- [2] BY FISCAL MONTH                                       (RECONCILIATION)
-- Compares : CDP staging transactions vs FCT_TRANSACTION__MW, month by month
-- Key      : fiscal year-month, e.g. '2026-07'
--            (staging: month of the transaction date; fact: month of
--            TRANSACTION_DATE through INT_CALENDAR__ENRICHED)
-- TTL_CUST : distinct customers in that month
-- DMD      : sale revenue in that month
-- Filters  : same as [1]
-- Fails if : any month differs by more than 5 customers or 5 revenue, or a
--            month exists on only one side
-- Why      : a missing or half-loaded month can hide inside the overall total
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'BY FISCAL MONTH', 'RECONCILIATION',
 'Distinct customers and sale revenue per fiscal year-month (key YYYY-MM), same window and filters as OVERALL TOTALS. Detects a missing or partially loaded month.',
$$select c.fiscal_year || '-' || lpad(c.fiscal_month, 2, '0') as key, count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = date(t.transactiondate) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c2 on c2.date = to_date(t.transactiontimestamp) and c2.fiscal_year >= 2023
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 1
where t.transactionid is not null
group by 1$$,
$$select c.fiscal_year || '-' || lpad(c.fiscal_month, 2, '0') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.id = f.transaction_date
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] BY CHANNEL                    (RECONCILIATION, legacy check BY CHANNEL)
-- Compares : channel split in staging vs channel split in FCT_TRANSACTION__MW
-- Key      : 'Digital' / 'Physical' / 'Other / Unknown'
--            (staging: ORGANIZATIONSUMMARY.TYPE of the store;
--             fact: CHANNEL_FLAG 1 = Digital, 2 = Physical)
-- TTL_CUST : distinct customers in the channel
-- DMD      : sale revenue in the channel
-- Filters  : same as [1]
-- Fails if : any channel differs by more than 5 customers or 5 revenue
-- Why      : proves the model maps every store to the right channel
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'BY CHANNEL', 'RECONCILIATION',
 'Distinct customers and sale revenue by channel. Staging uses ORGANIZATIONSUMMARY.TYPE (Digital / Physical); the fact uses CHANNEL_FLAG (1 = Digital, 2 = Physical, NULL = Other / Unknown). Detects wrong channel mapping.',
$$select coalesce(case os.type when 'Digital' then 'Digital' when 'Physical' then 'Physical' end, 'Other / Unknown') as key,
    count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = date(t.transactiondate) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c2 on c2.date = to_date(t.transactiontimestamp) and c2.fiscal_year >= 2023
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 1
left join EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__ORGANIZATIONSUMMARY os on os.id = t.organizationid
where t.transactionid is not null
group by 1$$,
$$select coalesce(case f.channel_flag when 1 then 'Digital' when 2 then 'Physical' end, 'Other / Unknown') as key,
    count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [4] BY PRICE TYPE                       (RECONCILIATION, legacy check BY FP)
-- Compares : price-type split in staging vs FCT_TRANSACTION__MW
-- Key      : 'Full Price' / 'Promotion' / 'Markdown' / 'Unknown'
--            (staging: C_FPMDITEM F / P / M, mapped the same way as the
--             model; fact: PRICE_TYPE)
-- TTL_CUST : distinct customers buying at that price type
-- DMD      : sale revenue at that price type
-- Filters  : same as [1]
-- Fails if : any price type differs by more than 5 customers or 5 revenue
-- Why      : proves the full price / promo / markdown mapping is correct
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'BY PRICE TYPE', 'RECONCILIATION',
 'Distinct customers and sale revenue by price type. Staging maps C_FPMDITEM F / P / M to Full Price / Promotion / Markdown, anything else to Unknown, exactly as the model. Detects wrong price-type mapping.',
$$select coalesce(case t.c_fpmditem when 'F' then 'Full Price' when 'P' then 'Promotion' when 'M' then 'Markdown' end, 'Unknown') as key,
    count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = date(t.transactiondate) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c2 on c2.date = to_date(t.transactiontimestamp) and c2.fiscal_year >= 2023
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 1
where t.transactionid is not null
group by 1$$,
$$select coalesce(f.price_type, 'Unknown') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [5] BY STORE ID                   (RECONCILIATION, legacy check BY STORE ID)
-- Compares : store-level totals in staging vs FCT_TRANSACTION__MW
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
('fct_transaction__mw', 'MW', 'BY STORE ID', 'RECONCILIATION',
 'Distinct customers and sale revenue per organization id (store). Detects a store that is missing, merged or mis-assigned in the fact.',
$$select coalesce(t.organizationid, 'Unknown') as key, count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = date(t.transactiondate) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c2 on c2.date = to_date(t.transactiontimestamp) and c2.fiscal_year >= 2023
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 1
where t.transactionid is not null
group by 1$$,
$$select coalesce(f.organization_id, 'Unknown') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [6] BY STATUS TYPE             (RECONCILIATION, legacy check BY STATUS TYPE)
-- Compares : customer status split in staging vs FCT_TRANSACTION__MW
-- Key      : 'New' / 'Continuing' / 'Reactivated' / 'Unknown'
--            (staging: C_STATUSTYPE; fact: HASH_KEY_STATUS_TYPE decoded
--             through DIM_TRANSACTION_STATUS_TYPE)
-- TTL_CUST : distinct customers with that status
-- DMD      : sale revenue with that status
-- Filters  : same as [1]; 'Unknown' holds the mastercustomerid -1 rows
-- Fails if : any status differs by more than 5 customers or 5 revenue
-- Why      : proves the status hash in the fact points to the right status
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'BY STATUS TYPE', 'RECONCILIATION',
 'Distinct customers and sale revenue by customer status type (New / Continuing / Reactivated). The fact only carries HASH_KEY_STATUS_TYPE, decoded through DIM_TRANSACTION_STATUS_TYPE. Unknown holds the mastercustomerid -1 rows.',
$$select coalesce(t.c_statustype, 'Unknown') as key, count(distinct t.mastercustomerid) as ttl_cust, round(sum(t.salerevenue), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = date(t.transactiondate) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c2 on c2.date = to_date(t.transactiontimestamp) and c2.fiscal_year >= 2023
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 1
where t.transactionid is not null
group by 1$$,
$$select coalesce(st.status_type, 'Unknown') as key, count(distinct f.master_customer_key) as ttl_cust, round(sum(f.sale_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_STATUS_TYPE st on st.hashkey_statustype = f.hash_key_status_type
where f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [7] UNITS AND MARGIN                                      (RECONCILIATION)
-- Compares : units and margin in staging vs FCT_TRANSACTION__MW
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
('fct_transaction__mw', 'MW', 'UNITS AND MARGIN', 'RECONCILIATION',
 'Total units (TTL_CUST = sum of quantity) and gross margin (DMD = sale revenue - cost basis). Promo allocation splits quantity and cost across promo messages; the fact total is rounded because quantity is fractional on promo rows.',
$$select 'ALL' as key, sum(t.quantity) as ttl_cust, round(sum(t.salerevenue - t.costbasis), 0) as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = date(t.transactiondate) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c2 on c2.date = to_date(t.transactiontimestamp) and c2.fiscal_year >= 2023
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 1
where t.transactionid is not null$$,
$$select 'ALL' as key, round(sum(f.quantity), 0) as ttl_cust, round(sum(f.sale_revenue - f.cost_basis), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
where f.transaction_id is not null$$),

-- --------------------------------------------------------------------------
-- [8] CUSTOMER ONLY ROWS                                    (RECONCILIATION)
-- Compares : loyalty members with no transactions, recomputed from staging,
--            vs the customer-only rows in FCT_TRANSACTION__MW
--            (rows where TRANSACTION_ID is NULL)
-- Key      : 'CUSTOMER_ONLY'
-- TTL_CUST : number of such members
-- DMD      : how many of them signed up online (ECOMM channel)
-- Filters  : staging - member signed up in fiscal year >= 2024 (bot
--            enrollments removed, INT_CUSTOMER_LOYALTY_SIGNUPS_MW__DEDUPLICATED),
--            exists in DIM_MASTER_CUSTOMER_KEY, and has NO transaction with a
--            timestamp in fiscal year >= 2024
-- Fails if : the member count or the online count differs by more than 5
-- Why      : these special rows feed loyalty sign-up reporting and are built
--            by a separate branch of the model
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'CUSTOMER ONLY ROWS', 'RECONCILIATION',
 'Customer-only rows: loyalty members who signed up in FY >= 2024 (bot-filtered sign-up) and have no transaction with a FY >= 2024 timestamp. TTL_CUST = members, DMD = members whose sign-up channel is ECOMM (loyalty_signup_channel = 1).',
$$select 'CUSTOMER_ONLY' as key, count(distinct cs.mastercustomerid) as ttl_cust,
    count(distinct iff(ls.loyalty_signup_channel_code = 'ECOMM', cs.mastercustomerid, null)) as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__CUSTOMERSUMMARY cs
left join EDW_MARKETING.DBT_INT_MARKETING.INT_CUSTOMER_LOYALTY_SIGNUPS_MW__DEDUPLICATED ls on ls.mastercustomerid = cs.mastercustomerid
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = cs.mastercustomerid and k.source = 1
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED tl on tl.date = date(ls.loyalty_signup_date) and tl.fiscal_year >= 2024
where not exists (
    select 1 from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY ts
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED cal on cal.date = date(ts.transactiontimestamp)
    where cal.fiscal_year >= 2024 and ts.mastercustomerid = cs.mastercustomerid)$$,
$$select 'CUSTOMER_ONLY' as key, count(*) as ttl_cust, sum(iff(f.loyalty_signup_channel = 1, 1, 0)) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
where f.transaction_id is null$$),

-- --------------------------------------------------------------------------
-- [9] DUPLICATE GRAIN                                            (INTEGRITY)
-- Compares : expected 0 vs number of duplicate row groups in the fact
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : groups of rows that share every grain column, x 10
--            (grain = transaction x product x promo x price type x line
--             attributes, plus one row per customer-only member)
-- DMD      : not used (0)
-- Fails if : even one duplicate group exists (1 x 10 = 10 > 5)
-- Why      : duplicate rows double revenue and customer counts in reports
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'DUPLICATE GRAIN', 'INTEGRITY',
 'No two fact rows share all grain columns (transaction x product x promo x price type x line attributes, plus one row per customer-only member). TTL_CUST = duplicated groups x 10; expected 0.',
$$select 'DUPLICATE_GRAIN' as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN' as key, count(*) * 10 as ttl_cust, 0 as dmd
from (
    select 1
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW
    group by promo_id, loyalty_key, transaction_date, organization_id, product_id, transaction_id, price_type,
        master_customer_key, hash_key_status_type, hash_key_loyalty, hash_key_transaction_attributes, channel_key,
        hash_key_loyalty_tier, reward_flag, employee_status_at_transaction, buyer_flag, loyaltysignupdate,
        min_loyalty_signup_date, max_loyalty_signup_date, c_loyaltyflag, email_capture_flag, loyalty_signup_channel,
        channel_flag, hashkey_statustype_mw, hash_key_payment, hash_key_geography
    having count(*) > 1
)$$),

-- --------------------------------------------------------------------------
-- [10] ORPHAN KEYS                                               (INTEGRITY)
-- Compares : expected 0 vs fact rows whose key has no match in its dimension
-- Keys     : ORPHAN_MASTER_CUSTOMER  -> DIM_MASTER_CUSTOMER_KEY
--            ORPHAN_PRODUCT          -> DIM_MARKETING_PRODUCT
--            ORPHAN_ORGANIZATION     -> DIM_ORGANIZATION (store_id)
--            ORPHAN_PROMO            -> DIM_PROMO
--            ORPHAN_CHANNEL          -> DIM_GA_CHANNEL
--            ORPHAN_DATE             -> DIM_MARKETING_DATE
--            ORPHAN_STATUS_TYPE      -> DIM_TRANSACTION_STATUS_TYPE
--            ORPHAN_TRANSACTION_ATTRIBUTES -> DIM_TRANSACTION_ATTRIBUTES
-- TTL_CUST : orphan rows for that key, x 10
-- DMD      : not used (0)
-- Rules    : customer-only rows are only checked for the customer key (they
--            have no transaction keys); promo id 0 or NULL is valid (no promo)
-- Fails if : any key has at least one orphan row
-- Why      : orphan rows disappear from reports that join to the dimension
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'ORPHAN KEYS', 'INTEGRITY',
 'Fact rows whose foreign key has no match in its dimension: master customer key, product, organization (store_id), promo, GA channel, date, status-type hash, transaction-attributes hash. Customer-only rows and promo 0 / NULL are exempt where valid. Each key = orphan rows x 10; expected 0.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('ORPHAN_MASTER_CUSTOMER'), ('ORPHAN_PRODUCT'), ('ORPHAN_ORGANIZATION'), ('ORPHAN_PROMO'), ('ORPHAN_CHANNEL'),
    ('ORPHAN_DATE'), ('ORPHAN_STATUS_TYPE'), ('ORPHAN_TRANSACTION_ATTRIBUTES')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(k.customer_id is null) as orphan_master_customer,
        count_if(f.transaction_id is not null and p.id is null) as orphan_product,
        count_if(f.transaction_id is not null and o.store_id is null) as orphan_organization,
        count_if(f.promo_id is not null and f.promo_id <> 0 and dp.id is null) as orphan_promo,
        count_if(f.transaction_id is not null and ga.id is null) as orphan_channel,
        count_if(f.transaction_id is not null and d.id is null) as orphan_date,
        count_if(f.transaction_id is not null and st.hashkey_statustype is null) as orphan_status_type,
        count_if(f.transaction_id is not null and ta.hashkey_transaction_attributes is null) as orphan_transaction_attributes
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
    left join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.customer_id = f.master_customer_key and k.source = 1
    left join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_PRODUCT p on p.id = f.product_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION o on o.store_id = f.organization_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_PROMO dp on dp.id = f.promo_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_GA_CHANNEL ga on ga.id = f.channel_key
    left join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE d on d.id = f.transaction_date
    left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_STATUS_TYPE st on st.hashkey_statustype = f.hash_key_status_type
    left join EDW_MARKETING.DBT_MARKETING.DIM_TRANSACTION_ATTRIBUTES ta on ta.hashkey_transaction_attributes = f.hash_key_transaction_attributes
) x
unpivot (ttl_cust for key in (orphan_master_customer, orphan_product, orphan_organization, orphan_promo, orphan_channel,
    orphan_date, orphan_status_type, orphan_transaction_attributes)) v$$),

-- --------------------------------------------------------------------------
-- [11] NULL AND DOMAIN                                           (INTEGRITY)
-- Compares : expected 0 vs rows breaking a column rule in the fact
-- Keys     : NULL_MASTER_CUSTOMER_KEY   - customer key is never NULL
--            NULL_TXN_REQUIRED_COLUMNS  - date, store, product, loyalty key,
--                                         channel, status / attribute hashes,
--                                         reward and channel flags present
--            INVALID_PRICE_TYPE         - only Full Price / Promotion / Markdown
--            CUSTOMER_ONLY_BAD_DEFAULTS - customer-only rows have promo 0,
--                                         channel 0, buyer flag 0, no date and
--                                         no revenue
--            NULL_TXN_MEASURES          - revenue, quantity and cost present
-- TTL_CUST : violating rows for that rule, x 10
-- DMD      : not used (0)
-- Rules    : negative quantity is allowed (returns)
-- Fails if : any rule has at least one violating row
-- Why      : blank or unexpected values break filters and totals in reports
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'NULL AND DOMAIN', 'INTEGRITY',
 'Master customer key never NULL; required columns on transaction rows not NULL; price_type in (Full Price, Promotion, Markdown); customer-only rows carry the model defaults (promo 0, channel 0, buyer flag 0, no date, no revenue); revenue, quantity and cost present. Returns (negative quantity) are allowed. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('NULL_MASTER_CUSTOMER_KEY'), ('NULL_TXN_REQUIRED_COLUMNS'), ('INVALID_PRICE_TYPE'), ('CUSTOMER_ONLY_BAD_DEFAULTS'), ('NULL_TXN_MEASURES')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.master_customer_key is null) as null_master_customer_key,
        count_if(f.transaction_id is not null and (f.transaction_date is null or f.organization_id is null
            or f.product_id is null or f.loyalty_key is null or f.channel_key is null or f.hash_key_status_type is null
            or f.hash_key_transaction_attributes is null or f.reward_flag is null or f.channel_flag is null)) as null_txn_required_columns,
        count_if(f.transaction_id is not null and (f.price_type is null or f.price_type not in ('Full Price', 'Promotion', 'Markdown'))) as invalid_price_type,
        count_if(f.transaction_id is null and (f.promo_id <> 0 or f.channel_key <> 0 or f.transaction_date is not null
            or f.sale_revenue is not null or f.buyer_flag <> 0)) as customer_only_bad_defaults,
        count_if(f.transaction_id is not null and (f.sale_revenue is null or f.quantity is null or f.cost_basis is null)) as null_txn_measures
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
) x
unpivot (ttl_cust for key in (null_master_customer_key, null_txn_required_columns, invalid_price_type,
    customer_only_bad_defaults, null_txn_measures)) v$$),

-- --------------------------------------------------------------------------
-- [12] FRESHNESS                                                 (FRESHNESS)
-- Compares : latest transaction date in staging vs latest transaction date
--            in FCT_TRANSACTION__MW
-- Key      : 'MAX_TRANSACTION_DATE'
-- TTL_CUST : that date as days since 2000-01-01, x 10
-- DMD      : not used (0)
-- Filters  : same as [1]; the model has no upper date bound, so today counts
-- Fails if : the fact is 1 day or more behind staging (1 x 10 = 10 > 5)
-- Why      : shows the fact was refreshed with the latest data
-- --------------------------------------------------------------------------
('fct_transaction__mw', 'MW', 'FRESHNESS', 'FRESHNESS',
 'Latest transaction date in the fact equals the latest eligible transaction date in staging (same filters as OVERALL TOTALS). TTL_CUST = days since 2000-01-01 x 10, so a lag of 1 day or more fails. The model has no upper date bound, so today counts.',
$$select 'MAX_TRANSACTION_DATE' as key, datediff('day', '2000-01-01'::date, max(date(t.transactiondate))) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY t
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = date(t.transactiondate) and c.fiscal_year >= 2024
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c2 on c2.date = to_date(t.transactiontimestamp) and c2.fiscal_year >= 2023
inner join EDW_MARKETING.DBT_MARKETING.DIM_MASTER_CUSTOMER_KEY k on k.mastercustomerid = t.mastercustomerid and k.source = 1
where t.transactionid is not null$$,
$$select 'MAX_TRANSACTION_DATE' as key, datediff('day', '2000-01-01'::date, max(to_date(f.transaction_date::varchar, 'YYYYMMDD'))) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__MW f
where f.transaction_id is not null$$);
