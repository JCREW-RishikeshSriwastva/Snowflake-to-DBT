/*
================================================================================
 BVT - J.Crew | File 18: fct_ga4_marketing_channel_daily (8 checks)
--------------------------------------------------------------------------------
 Business rules mirrored from the model (staging side):
   - grain session_date_id x geo_id x channel_id x device_id; delete+insert
     on session_date_id over the last var('ga4_reload_days') = 5 days
   - sessions = STG_GA4__DIM_SESSION_JC inner join INT_CALENDAR__ENRICHED,
     keys rebuilt with the ga4_geo_key / ga4_channel_key / ga4_device_key
     expressions (macros/ga4_keys.sql)
   - STG_GA4__FACT_SESSION_JC LEFT JOINed on session_key (sessions without
     engagement still count, design D44)
   - number_of_transactions, revenue, unit_cost, units_sold hardcoded 0
   - reconciliation uses the 5-day reload window; freshness / integrity use
     the last 7 complete days (all queries bounded on current_date)
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] DAILY TOTALS                                        (RECONCILIATION)
-- Compares : GA4 staging sessions (STG_GA4__DIM_SESSION_JC + STG_GA4__FACT_SESSION_JC)
--            vs FCT_GA4_MARKETING_CHANNEL_DAILY, day by day
-- Key      : session date 'YYYY-MM-DD'
-- TTL_CUST : distinct sessions (fact: sum of SESSION_COUNT)
-- DMD      : total page views (fact: sum of TOTAL_PAGE_VIEWS)
-- Filters  : last 5 complete days (current_date - 5 .. yesterday) = the
--            model reload window var('ga4_reload_days') = 5; sessions joined to INT_CALENDAR__ENRICHED;
--            FACT_SESSION_JC LEFT JOINed on session_key (bounded to session_date
--            current_date - 6 .. today)
-- Fails if : any day differs by more than 5 sessions or 5 page views, or a
--            day exists on only one side
-- Why      : catches sessions dropped or duplicated by the keyed join and page
--            views lost in the FACT_SESSION_JC left join
-- --------------------------------------------------------------------------
('fct_ga4_marketing_channel_daily', 'JC', 'DAILY TOTALS', 'RECONCILIATION',
 'Distinct sessions and total page views per session date for the last 5 complete days (reload window). Staging mirrors the model: DIM_SESSION_JC inner join calendar, LEFT JOIN FACT_SESSION_JC on session_key (sessions without engagement still count). Each session sits in exactly one grain row, so the fact SESSION_COUNT is summed.',
$$with s as (
    select
        abs(to_number(hash(ifnull(to_varchar(s.geo_city), '') || ifnull(to_varchar(s.geo_metro), '') || ifnull(to_varchar(s.geo_region), '')
            || ifnull(to_varchar(s.geo_country), '') || ifnull(to_varchar(s.geo_continent), '')))) as geo_id,
        abs(to_number(hash(ifnull(to_varchar(s.session_source), ''), ifnull(to_varchar(s.session_medium), ''), ifnull(to_varchar(s.marketing_channel_source), '')))) as channel_id,
        abs(to_number(hash(ifnull(to_varchar(s.device), ''), case when s.is_app = true then 'App' else 'Web' end))) as device_id,
        c.id as session_date_id, c.date as session_date, s.session_key, s.is_engaged_session,
        coalesce(s.marketing_channel_source, 'Unknown') as channel_label,
        coalesce(s.device, 'Unknown') || ' / ' || case when s.is_app = true then 'App' else 'Web' end as device_label
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__DIM_SESSION_JC s
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = s.session_date
    where s.session_date between dateadd(day, -5, current_date()) and dateadd(day, -1, current_date())
)
select to_char(s.session_date, 'YYYY-MM-DD') as key, count(distinct s.session_key) as ttl_cust, coalesce(sum(fs.total_page_views), 0) as dmd
from s
left join EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_SESSION_JC fs on fs.session_key = s.session_key and fs.session_date between dateadd(day, -6, current_date()) and current_date()
group by 1$$,
$$select to_char(to_date(f.session_date_id::varchar, 'YYYYMMDD'), 'YYYY-MM-DD') as key, sum(f.session_count) as ttl_cust, coalesce(sum(f.total_page_views), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_MARKETING_CHANNEL_DAILY f
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [2] BY CHANNEL                                          (RECONCILIATION)
-- Compares : GA4 staging sessions vs FCT_GA4_MARKETING_CHANNEL_DAILY by
--            last-touch channel (MARKETING_CHANNEL_SOURCE)
-- Key      : channel label, e.g. 'Paid Search' ('Unknown' when NULL)
--            (fact: label from DIM_GA4_CHANNEL via CHANNEL_ID)
-- TTL_CUST : distinct sessions
-- DMD      : engaged sessions
-- Filters  : same window as [1]
-- Fails if : any label differs by more than 5 sessions or 5 engaged sessions
-- Why      : proves the channel key is built from the right session attributes
-- --------------------------------------------------------------------------
('fct_ga4_marketing_channel_daily', 'JC', 'BY CHANNEL', 'RECONCILIATION',
 'Distinct sessions and engaged sessions by last-touch channel (MARKETING_CHANNEL_SOURCE) for the last 5 complete days. Staging uses the raw session labels; the fact resolves CHANNEL_ID through DIM_GA4_CHANNEL. Detects wrong key mapping.',
$$with s as (
    select
        abs(to_number(hash(ifnull(to_varchar(s.geo_city), '') || ifnull(to_varchar(s.geo_metro), '') || ifnull(to_varchar(s.geo_region), '')
            || ifnull(to_varchar(s.geo_country), '') || ifnull(to_varchar(s.geo_continent), '')))) as geo_id,
        abs(to_number(hash(ifnull(to_varchar(s.session_source), ''), ifnull(to_varchar(s.session_medium), ''), ifnull(to_varchar(s.marketing_channel_source), '')))) as channel_id,
        abs(to_number(hash(ifnull(to_varchar(s.device), ''), case when s.is_app = true then 'App' else 'Web' end))) as device_id,
        c.id as session_date_id, c.date as session_date, s.session_key, s.is_engaged_session,
        coalesce(s.marketing_channel_source, 'Unknown') as channel_label,
        coalesce(s.device, 'Unknown') || ' / ' || case when s.is_app = true then 'App' else 'Web' end as device_label
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__DIM_SESSION_JC s
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = s.session_date
    where s.session_date between dateadd(day, -5, current_date()) and dateadd(day, -1, current_date())
)
select s.channel_label as key, count(distinct s.session_key) as ttl_cust, count(distinct iff(s.is_engaged_session = true, s.session_key, null)) as dmd
from s
group by 1$$,
$$select coalesce(ch.session_last_touch_channel, 'Unknown') as key, sum(f.session_count) as ttl_cust, sum(f.engaged_session) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_MARKETING_CHANNEL_DAILY f
left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_CHANNEL ch on ch.id = f.channel_id
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] BY DEVICE                                           (RECONCILIATION)
-- Compares : GA4 staging sessions vs FCT_GA4_MARKETING_CHANNEL_DAILY by
--            device type / platform (App or Web)
-- Key      : '<device> / <App|Web>' ('Unknown' when NULL)
--            (fact: labels from DIM_GA4_DEVICE via DEVICE_ID)
-- TTL_CUST : distinct sessions
-- DMD      : engaged sessions
-- Filters  : same window as [1]
-- Fails if : any label differs by more than 5 sessions or 5 engaged sessions
-- Why      : proves the device key / App-Web platform mapping is correct
-- --------------------------------------------------------------------------
('fct_ga4_marketing_channel_daily', 'JC', 'BY DEVICE', 'RECONCILIATION',
 'Distinct sessions and engaged sessions by device type / platform (App or Web) for the last 5 complete days. Staging uses the raw session labels; the fact resolves DEVICE_ID through DIM_GA4_DEVICE. Detects wrong key mapping.',
$$with s as (
    select
        abs(to_number(hash(ifnull(to_varchar(s.geo_city), '') || ifnull(to_varchar(s.geo_metro), '') || ifnull(to_varchar(s.geo_region), '')
            || ifnull(to_varchar(s.geo_country), '') || ifnull(to_varchar(s.geo_continent), '')))) as geo_id,
        abs(to_number(hash(ifnull(to_varchar(s.session_source), ''), ifnull(to_varchar(s.session_medium), ''), ifnull(to_varchar(s.marketing_channel_source), '')))) as channel_id,
        abs(to_number(hash(ifnull(to_varchar(s.device), ''), case when s.is_app = true then 'App' else 'Web' end))) as device_id,
        c.id as session_date_id, c.date as session_date, s.session_key, s.is_engaged_session,
        coalesce(s.marketing_channel_source, 'Unknown') as channel_label,
        coalesce(s.device, 'Unknown') || ' / ' || case when s.is_app = true then 'App' else 'Web' end as device_label
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__DIM_SESSION_JC s
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED c on c.date = s.session_date
    where s.session_date between dateadd(day, -5, current_date()) and dateadd(day, -1, current_date())
)
select s.device_label as key, count(distinct s.session_key) as ttl_cust, count(distinct iff(s.is_engaged_session = true, s.session_key, null)) as dmd
from s
group by 1$$,
$$select coalesce(dv.device_type, 'Unknown') || ' / ' || coalesce(dv.platform, 'Unknown') as key, sum(f.session_count) as ttl_cust, sum(f.engaged_session) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_MARKETING_CHANNEL_DAILY f
left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_DEVICE dv on dv.id = f.device_id
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [4] DUPLICATE GRAIN                                          (INTEGRITY)
-- Compares : 0 vs the number of duplicated grain combinations in the fact
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : duplicated session_date_id x geo_id x channel_id x device_id
--            combinations x 10
-- DMD      : not used (0)
-- Filters  : fact rows with session_date_id in the last 7 complete days
-- Fails if : at least one grain combination appears more than once
-- Why      : delete+insert on session_date_id must leave one row per grain
-- --------------------------------------------------------------------------
('fct_ga4_marketing_channel_daily', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'Grain session_date_id x geo_id x channel_id x device_id is unique over the last 7 complete days. TTL_CUST = duplicated combinations x 10.',
$$select 'DUPLICATE_GRAIN' as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN' as key, count(*) * 10 as ttl_cust, 0 as dmd
from (
    select f.session_date_id, f.geo_id, f.channel_id, f.device_id
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_MARKETING_CHANNEL_DAILY f
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
    group by f.session_date_id, f.geo_id, f.channel_id, f.device_id
    having count(*) > 1
) d$$),

-- --------------------------------------------------------------------------
-- [5] ORPHAN KEYS                                              (INTEGRITY)
-- Compares : 0 vs fact rows whose key has no dimension row
-- Key      : 'ORPHAN_GEO_ID' / 'ORPHAN_CHANNEL_ID' / 'ORPHAN_DEVICE_ID' /
--            'ORPHAN_SESSION_DATE_ID'
-- TTL_CUST : orphan rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days; dims DIM_GA4_GEOGRAPHY,
--            DIM_GA4_CHANNEL, DIM_GA4_DEVICE, DIM_MARKETING_DATE
-- Fails if : any key has at least one unmatched row
-- Why      : the dims are built from the same sessions with the same key macros,
--            so an unmatched key means a key or dim build defect
-- --------------------------------------------------------------------------
('fct_ga4_marketing_channel_daily', 'JC', 'ORPHAN KEYS', 'INTEGRITY',
 'GEO_ID, CHANNEL_ID, DEVICE_ID exist in DIM_GA4_GEOGRAPHY / DIM_GA4_CHANNEL / DIM_GA4_DEVICE and SESSION_DATE_ID exists in DIM_MARKETING_DATE, last 7 complete days. Each key = orphan rows x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('ORPHAN_GEO_ID'), ('ORPHAN_CHANNEL_ID'), ('ORPHAN_DEVICE_ID'), ('ORPHAN_SESSION_DATE_ID')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.geo_id is not null and g.id is null) as orphan_geo_id,
        count_if(f.channel_id is not null and ch.id is null) as orphan_channel_id,
        count_if(f.device_id is not null and dv.id is null) as orphan_device_id,
        count_if(f.session_date_id is not null and dt.id is null) as orphan_session_date_id
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_MARKETING_CHANNEL_DAILY f
    left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_GEOGRAPHY g on g.id = f.geo_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_CHANNEL ch on ch.id = f.channel_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_DEVICE dv on dv.id = f.device_id
    left join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE dt on dt.id = f.session_date_id
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (orphan_geo_id, orphan_channel_id, orphan_device_id, orphan_session_date_id)) v$$),

-- --------------------------------------------------------------------------
-- [6] DAYS LOADED LAST 7                                       (FRESHNESS)
-- Compares : expected 7 days vs distinct session dates present in the fact
-- Key      : 'DAYS_LOADED_LAST_7'
-- TTL_CUST : number of days x 10 (staging 7 x 10 = 70)
-- DMD      : not used (0)
-- Filters  : session_date_id in the last 7 complete days (current_date - 7 ..
--            yesterday)
-- Fails if : any of the 7 days is missing (6 x 10 = 60, diff 10 > 5)
-- Why      : shows every recent day was loaded and the incremental run is current
-- --------------------------------------------------------------------------
('fct_ga4_marketing_channel_daily', 'JC', 'DAYS LOADED LAST 7', 'FRESHNESS',
 'Every one of the last 7 complete days (ending yesterday) has rows in the fact. TTL_CUST = distinct session dates x 10, expected 70.',
$$select 'DAYS_LOADED_LAST_7' as key, 70 as ttl_cust, 0 as dmd$$,
$$select 'DAYS_LOADED_LAST_7' as key, count(distinct f.session_date_id) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_MARKETING_CHANNEL_DAILY f
where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))$$),

-- --------------------------------------------------------------------------
-- [7] MEASURE SANITY                                           (INTEGRITY)
-- Compares : 0 vs fact rows breaking a measure rule
-- Key      : 'ENGAGED_GT_SESSIONS' / 'ZERO_OR_NULL_SESSIONS' / 'NEGATIVE_MEASURES' /
--            'NULL_KEYS'
-- TTL_CUST : violating rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days
-- Fails if : any rule has at least one violating row
-- Why      : engaged sessions are a subset of sessions, every grain row comes
--            from at least one session, and event counts cannot be negative
-- --------------------------------------------------------------------------
('fct_ga4_marketing_channel_daily', 'JC', 'MEASURE SANITY', 'INTEGRITY',
 'ENGAGED_SESSION <= SESSION_COUNT; SESSION_COUNT > 0 on every row; no negative engagement measure; grain keys and surrogate key not NULL. Last 7 complete days. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('ENGAGED_GT_SESSIONS'), ('ZERO_OR_NULL_SESSIONS'), ('NEGATIVE_MEASURES'), ('NULL_KEYS')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.engaged_session > f.session_count) as engaged_gt_sessions,
        count_if(coalesce(f.session_count, 0) <= 0) as zero_or_null_sessions,
        count_if(least(coalesce(f.engaged_session, 0), coalesce(f.count_distinct_user, 0), coalesce(f.total_page_views, 0), coalesce(f.login, 0), coalesce(f.welcome, 0), coalesce(f.pdp_views, 0), coalesce(f.search_results_views, 0), coalesce(f.view_item, 0), coalesce(f.select_item, 0), coalesce(f.add_to_cart, 0), coalesce(f.remove_from_cart, 0), coalesce(f.view_cart, 0), coalesce(f.add_to_favorite, 0), coalesce(f.remove_from_favorite, 0)) < 0) as negative_measures,
        count_if(f.geo_id is null or f.channel_id is null or f.device_id is null or f.session_date_id is null or f.marketing_channel_daily_key is null) as null_keys
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_MARKETING_CHANNEL_DAILY f
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (engaged_gt_sessions, zero_or_null_sessions, negative_measures, null_keys)) v$$),

-- --------------------------------------------------------------------------
-- [8] PLACEHOLDER MEASURES                                     (INTEGRITY)
-- Compares : 0 vs fact rows where a hardcoded placeholder measure is not 0
-- Key      : 'NONZERO_NUMBER_OF_TRANSACTIONS' / 'NONZERO_REVENUE' /
--            'NONZERO_UNIT_COST' / 'NONZERO_UNITS_SOLD'
-- TTL_CUST : violating rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days
-- Fails if : any placeholder is non-zero on at least one row
-- Why      : the model hardcodes these to 0 (design D45, deprecated); a non-zero
--            value means the model or the table drifted from the contract
-- --------------------------------------------------------------------------
('fct_ga4_marketing_channel_daily', 'JC', 'PLACEHOLDER MEASURES', 'INTEGRITY',
 'NUMBER_OF_TRANSACTIONS, REVENUE, UNIT_COST and UNITS_SOLD are hardcoded 0 in the model (design D45) and must be 0 on every row, last 7 complete days. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('NONZERO_NUMBER_OF_TRANSACTIONS'), ('NONZERO_REVENUE'), ('NONZERO_UNIT_COST'), ('NONZERO_UNITS_SOLD')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(coalesce(f.number_of_transactions, 0) <> 0) as nonzero_number_of_transactions,
        count_if(coalesce(f.revenue, 0) <> 0) as nonzero_revenue,
        count_if(coalesce(f.unit_cost, 0) <> 0) as nonzero_unit_cost,
        count_if(coalesce(f.units_sold, 0) <> 0) as nonzero_units_sold
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_MARKETING_CHANNEL_DAILY f
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (nonzero_number_of_transactions, nonzero_revenue, nonzero_unit_cost, nonzero_units_sold)) v$$);
