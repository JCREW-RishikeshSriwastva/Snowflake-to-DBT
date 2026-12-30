/*
================================================================================
 BVT - J.Crew | File 17: fct_ga4_item_performance_daily (7 checks)
--------------------------------------------------------------------------------
 Business rules mirrored from the model (staging side):
   - grain material_id (product hash) x event_date_id; delete+insert on
     event_date_id over the last var('ga4_reload_days') = 5 days to yesterday
   - branch 1: STG_GA4__ITEM_PERFORMANCE_JC inner join INT_CALENDAR__ENRICHED,
     LEFT JOIN PRODUCTSUMMARY, distinct DIM_ITEM_JC, category xref / summary
     (legacy fan-out kept); cart_additions, pdp_views, wishlist_adds
   - branch 2: view_item from FCT_GA4_SESSION_ITEM; branches UNIONed
   - units_sold, revenue, cost hardcoded 0
   - reconciliation uses the 5-day reload window; freshness / integrity use
     the last 7 complete days (all queries bounded on current_date)
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] DAILY TOTALS                                        (RECONCILIATION)
-- Compares : GA4 staging item performance (STG_GA4__ITEM_PERFORMANCE_JC) vs
--            FCT_GA4_ITEM_PERFORMANCE_DAILY, day by day
-- Key      : event date 'YYYY-MM-DD'
-- TTL_CUST : cart additions (sum of CART_ADDITIONS)
-- DMD      : PDP views (sum of PDP_VIEWS)
-- Filters  : last 5 complete days (current_date - 5 .. yesterday) = the
--            model reload window var('ga4_reload_days') = 5; same LEFT JOINs as the model
--            (PRODUCTSUMMARY, distinct DIM_ITEM_JC, PRODUCTCATEGORYXREF,
--            PRODUCTCATEGORYSUMMARY) so the legacy category fan-out is reproduced
-- Fails if : any day differs by more than 5 cart additions or 5 PDP views, or a
--            day exists on only one side
-- Why      : catches item performance rows dropped or multiplied by the product /
--            category joins; the per-row sums add up to the per-day total whatever
--            the product hash, so the hash is not rebuilt here
-- --------------------------------------------------------------------------
('fct_ga4_item_performance_daily', 'JC', 'DAILY TOTALS', 'RECONCILIATION',
 'Sum of cart additions and PDP views per event date, last 5 complete days (reload window). Staging repeats the model joins (PRODUCTSUMMARY, distinct DIM_ITEM_JC, category xref / summary) so the fan-out matches; the view_item branch adds 0 to these measures.',
$$select to_char(c.date, 'YYYY-MM-DD') as key, coalesce(sum(ip.cart_additions), 0) as ttl_cust, coalesce(sum(ip.pdp_views), 0) as dmd
from EDW_MARKETING.DBT_STG_GA4.STG_GA4__ITEM_PERFORMANCE_JC ip
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = ip.event_date
left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY ps on ip.material_id = ps.id
left join (select distinct material_id, division_name, style_id from EDW_MARKETING.DBT_STG_GA4.STG_GA4__DIM_ITEM_JC) ct on ps.id = ct.material_id
left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF px on px.productid = ps.id
left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYSUMMARY pcs on pcs.id = px.productcategoryid
where ip.event_date between dateadd(day, -5, current_date()) and dateadd(day, -1, current_date())
group by 1$$,
$$select to_char(to_date(f.event_date_id::varchar, 'YYYYMMDD'), 'YYYY-MM-DD') as key, coalesce(sum(f.cart_additions), 0) as ttl_cust, coalesce(sum(f.pdp_views), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_ITEM_PERFORMANCE_DAILY f
where f.event_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [2] DAILY WISHLIST AND VIEW ITEM                        (RECONCILIATION)
-- Compares : wishlist adds from STG_GA4__ITEM_PERFORMANCE_JC and view_item from
--            FCT_GA4_SESSION_ITEM vs FCT_GA4_ITEM_PERFORMANCE_DAILY, day by day
-- Key      : event date 'YYYY-MM-DD'
-- TTL_CUST : wishlist adds (sum of WISHLIST_ADDS)
-- DMD      : view_item events (sum of VIEW_ITEM; upstream = FCT_GA4_SESSION_ITEM
--            by session_date_id, NULL material included)
-- Filters  : same as [1]; FCT_GA4_SESSION_ITEM session_date_id in the same 5 days
-- Fails if : any day differs by more than 5 wishlist adds or 5 view_item events
-- Why      : checks the second UNION branch (view_item from the session item fact)
--            is carried over in full
-- --------------------------------------------------------------------------
('fct_ga4_item_performance_daily', 'JC', 'DAILY WISHLIST AND VIEW ITEM', 'RECONCILIATION',
 'Sum of wishlist adds (from ITEM_PERFORMANCE_JC, same joins as DAILY TOTALS) and of view_item (from upstream FCT_GA4_SESSION_ITEM) per date, last 5 complete days.',
$$select coalesce(a.key, b.key) as key, coalesce(a.ttl_cust, 0) as ttl_cust, coalesce(b.dmd, 0) as dmd
from (
    select to_char(c.date, 'YYYY-MM-DD') as key, coalesce(sum(ip.wishlist_adds), 0) as ttl_cust
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__ITEM_PERFORMANCE_JC ip
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = ip.event_date
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTSUMMARY ps on ip.material_id = ps.id
    left join (select distinct material_id, division_name, style_id from EDW_MARKETING.DBT_STG_GA4.STG_GA4__DIM_ITEM_JC) ct on ps.id = ct.material_id
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYXREF px on px.productid = ps.id
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__PRODUCTCATEGORYSUMMARY pcs on pcs.id = px.productcategoryid
    where ip.event_date between dateadd(day, -5, current_date()) and dateadd(day, -1, current_date())
    group by 1
) a
full outer join (
    select to_char(to_date(si.session_date_id::varchar, 'YYYYMMDD'), 'YYYY-MM-DD') as key, coalesce(sum(si.view_item), 0) as dmd
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM si
    where si.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
    group by 1
) b on b.key = a.key$$,
$$select to_char(to_date(f.event_date_id::varchar, 'YYYYMMDD'), 'YYYY-MM-DD') as key, coalesce(sum(f.wishlist_adds), 0) as ttl_cust, coalesce(sum(f.view_item), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_ITEM_PERFORMANCE_DAILY f
where f.event_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] DUPLICATE GRAIN                                          (INTEGRITY)
-- Compares : 0 vs the number of duplicated product x date combinations
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : duplicated material_id x event_date_id combinations x 10
--            (NULL material_id counts as one value)
-- DMD      : not used (0)
-- Filters  : fact rows with event_date_id in the last 7 complete days
-- Fails if : at least one combination appears more than once
-- Why      : the model aggregates to one row per product and day; the legacy
--            procedure duplicated later dates, which this model must not do
-- --------------------------------------------------------------------------
('fct_ga4_item_performance_daily', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'Grain material_id x event_date_id is unique over the last 7 complete days (NULL material_id grouped as one value). TTL_CUST = duplicated combinations x 10.',
$$select 'DUPLICATE_GRAIN' as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN' as key, count(*) * 10 as ttl_cust, 0 as dmd
from (
    select f.material_id, f.event_date_id
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_ITEM_PERFORMANCE_DAILY f
    where f.event_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
    group by f.material_id, f.event_date_id
    having count(*) > 1
) d$$),

-- --------------------------------------------------------------------------
-- [4] ORPHAN KEYS                                              (INTEGRITY)
-- Compares : 0 vs fact rows whose date key has no DIM_MARKETING_DATE row
-- Key      : 'ORPHAN_EVENT_DATE_ID'
-- TTL_CUST : orphan rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days; MATERIAL_ID is not checked
--            against DIM_MARKETING_PRODUCT (ITEM_PERFORMANCE_JC.style_id fallback
--            hashes and NULL material from the session item branch are expected)
-- Fails if : at least one row has an unmatched date key
-- Why      : every event date comes from the calendar, so an unmatched key is a
--            defect
-- --------------------------------------------------------------------------
('fct_ga4_item_performance_daily', 'JC', 'ORPHAN KEYS', 'INTEGRITY',
 'EVENT_DATE_ID exists in DIM_MARKETING_DATE, last 7 complete days. MATERIAL_ID is not checked (style_id fallback hashes and NULL material are expected). TTL_CUST = orphan rows x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('ORPHAN_EVENT_DATE_ID')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.event_date_id is not null and dt.id is null) as orphan_event_date_id
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_ITEM_PERFORMANCE_DAILY f
    left join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE dt on dt.id = f.event_date_id
    where f.event_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (orphan_event_date_id)) v$$),

-- --------------------------------------------------------------------------
-- [5] DAYS LOADED LAST 7                                       (FRESHNESS)
-- Compares : expected 7 days vs distinct event dates present in the fact
-- Key      : 'DAYS_LOADED_LAST_7'
-- TTL_CUST : number of days x 10 (staging 7 x 10 = 70)
-- DMD      : not used (0)
-- Filters  : event_date_id in the last 7 complete days (current_date - 7 ..
--            yesterday)
-- Fails if : any of the 7 days is missing (6 x 10 = 60, diff 10 > 5)
-- Why      : shows every recent day was loaded and the incremental run is current
-- --------------------------------------------------------------------------
('fct_ga4_item_performance_daily', 'JC', 'DAYS LOADED LAST 7', 'FRESHNESS',
 'Every one of the last 7 complete days (ending yesterday) has rows in the fact. TTL_CUST = distinct event dates x 10, expected 70.',
$$select 'DAYS_LOADED_LAST_7' as key, 70 as ttl_cust, 0 as dmd$$,
$$select 'DAYS_LOADED_LAST_7' as key, count(distinct f.event_date_id) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_ITEM_PERFORMANCE_DAILY f
where f.event_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))$$),

-- --------------------------------------------------------------------------
-- [6] MEASURE SANITY                                           (INTEGRITY)
-- Compares : 0 vs fact rows breaking a measure rule
-- Key      : 'NEGATIVE_MEASURES' / 'NULL_KEYS'
-- TTL_CUST : violating rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days
-- Fails if : any rule has at least one violating row
-- Why      : event counts cannot be negative and every row needs a date and a
--            surrogate key
-- --------------------------------------------------------------------------
('fct_ga4_item_performance_daily', 'JC', 'MEASURE SANITY', 'INTEGRITY',
 'CART_ADDITIONS, PDP_VIEWS, WISHLIST_ADDS, VIEW_ITEM not negative; EVENT_DATE_ID and ITEM_PERFORMANCE_DAILY_KEY not NULL. Last 7 complete days. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('NEGATIVE_MEASURES'), ('NULL_KEYS')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(least(coalesce(f.cart_additions, 0), coalesce(f.pdp_views, 0), coalesce(f.wishlist_adds, 0), coalesce(f.view_item, 0)) < 0) as negative_measures,
        count_if(f.event_date_id is null or f.item_performance_daily_key is null) as null_keys
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_ITEM_PERFORMANCE_DAILY f
    where f.event_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (negative_measures, null_keys)) v$$),

-- --------------------------------------------------------------------------
-- [7] PLACEHOLDER MEASURES                                     (INTEGRITY)
-- Compares : 0 vs fact rows where a hardcoded placeholder measure is not 0
-- Key      : 'NONZERO_UNITS_SOLD' / 'NONZERO_REVENUE' / 'NONZERO_COST'
-- TTL_CUST : violating rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days
-- Fails if : any placeholder is non-zero on at least one row
-- Why      : the model hardcodes these to 0 in both UNION branches
-- --------------------------------------------------------------------------
('fct_ga4_item_performance_daily', 'JC', 'PLACEHOLDER MEASURES', 'INTEGRITY',
 'UNITS_SOLD, REVENUE and COST are hardcoded 0 in the model and must be 0 on every row, last 7 complete days. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('NONZERO_UNITS_SOLD'), ('NONZERO_REVENUE'), ('NONZERO_COST')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(coalesce(f.units_sold, 0) <> 0) as nonzero_units_sold,
        count_if(coalesce(f.revenue, 0) <> 0) as nonzero_revenue,
        count_if(coalesce(f.cost, 0) <> 0) as nonzero_cost
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_ITEM_PERFORMANCE_DAILY f
    where f.event_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (nonzero_units_sold, nonzero_revenue, nonzero_cost)) v$$);
