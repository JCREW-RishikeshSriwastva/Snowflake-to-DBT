/*
================================================================================
 BVT - J.Crew | File 19: fct_ga4_session_item (8 checks)
--------------------------------------------------------------------------------
 Business rules mirrored from the model (staging side):
   - grain session_key x material_id (product hash, NULL when no items);
     delete+insert on session_date_id over the last 5 days to yesterday
   - keyed sessions LEFT JOIN STG_GA4__FACT_ITEM_EVENT_JC on session_key
     LEFT JOIN INT_GA4_ITEMS__MAPPED_TO_PRODUCTS on material_id
   - pdp_views / add_to_favorite / add_to_cart from the event flags,
     view_item = event_name 'view_item'
   - revenue, unit_sold, unit_cost, view_cart hardcoded 0
   - reconciliation uses the 5-day reload window; freshness / integrity use
     the last 7 complete days (all queries bounded on current_date)
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] DAILY TOTALS                                        (RECONCILIATION)
-- Compares : GA4 staging sessions + item events (STG_GA4__DIM_SESSION_JC,
--            STG_GA4__FACT_ITEM_EVENT_JC, mapped through
--            INT_GA4_ITEMS__MAPPED_TO_PRODUCTS) vs FCT_GA4_SESSION_ITEM, day by day
-- Key      : session date 'YYYY-MM-DD'
-- TTL_CUST : distinct sessions
-- DMD      : PDP views (sum of IS_PDP_VIEW = true events, after the
--            product mapping fan-out, as in the model)
-- Filters  : last 5 complete days (current_date - 5 .. yesterday) = the
--            model reload window var('ga4_reload_days') = 5; item events LEFT JOINed on session_key
--            (bounded to event_date current_date - 6 .. today)
-- Fails if : any day differs by more than 5 sessions or 5 PDP views, or a day
--            exists on only one side
-- Why      : catches sessions without items being dropped and PDP views lost or
--            multiplied by the material -> product mapping
-- --------------------------------------------------------------------------
('fct_ga4_session_item', 'JC', 'DAILY TOTALS', 'RECONCILIATION',
 'Distinct sessions and PDP views per session date, last 5 complete days (reload window). Staging mirrors the model: sessions LEFT JOIN FACT_ITEM_EVENT_JC on session_key LEFT JOIN INT_GA4_ITEMS__MAPPED_TO_PRODUCTS on material_id, so the mapping fan-out is reproduced.',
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
),
e as (
    select session_key, material_id, event_name, is_pdp_view, is_add_to_favorite, is_add_to_cart
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_ITEM_EVENT_JC
    where event_date between dateadd(day, -6, current_date()) and current_date()
),
j as (
    select s.*, m.product_hash, e.event_name, e.is_pdp_view, e.is_add_to_favorite, e.is_add_to_cart
    from s
    left join e on e.session_key = s.session_key
    left join EDW_MARKETING.DBT_INT_MARKETING.INT_GA4_ITEMS__MAPPED_TO_PRODUCTS m on m.material_id = e.material_id
)
select to_char(j.session_date, 'YYYY-MM-DD') as key, count(distinct j.session_key) as ttl_cust, sum(iff(j.is_pdp_view = true, 1, 0)) as dmd
from j
group by 1$$,
$$select to_char(to_date(f.session_date_id::varchar, 'YYYYMMDD'), 'YYYY-MM-DD') as key, count(distinct f.session_key) as ttl_cust, coalesce(sum(f.pdp_views), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM f
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [2] BY CHANNEL                                          (RECONCILIATION)
-- Compares : GA4 staging sessions + item events vs FCT_GA4_SESSION_ITEM by
--            last-touch channel
-- Key      : channel label ('Unknown' when NULL)
--            (fact: label from DIM_GA4_CHANNEL via CHANNEL_ID)
-- TTL_CUST : distinct sessions
-- DMD      : add-to-cart events
-- Filters  : same as [1]
-- Fails if : any label differs by more than 5 sessions or 5 add-to-cart events
-- Why      : proves the channel key on the session item rows is correct
-- --------------------------------------------------------------------------
('fct_ga4_session_item', 'JC', 'BY CHANNEL', 'RECONCILIATION',
 'Distinct sessions and add-to-cart events by channel, last 5 complete days, same joins as DAILY TOTALS. The fact resolves CHANNEL_ID through DIM_GA4_CHANNEL.',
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
),
e as (
    select session_key, material_id, event_name, is_pdp_view, is_add_to_favorite, is_add_to_cart
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_ITEM_EVENT_JC
    where event_date between dateadd(day, -6, current_date()) and current_date()
),
j as (
    select s.*, m.product_hash, e.event_name, e.is_pdp_view, e.is_add_to_favorite, e.is_add_to_cart
    from s
    left join e on e.session_key = s.session_key
    left join EDW_MARKETING.DBT_INT_MARKETING.INT_GA4_ITEMS__MAPPED_TO_PRODUCTS m on m.material_id = e.material_id
)
select j.channel_label as key, count(distinct j.session_key) as ttl_cust, sum(iff(j.is_add_to_cart = true, 1, 0)) as dmd
from j
group by 1$$,
$$select coalesce(ch.session_last_touch_channel, 'Unknown') as key, count(distinct f.session_key) as ttl_cust, coalesce(sum(f.add_to_cart), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM f
left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_CHANNEL ch on ch.id = f.channel_id
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] BY DEVICE                                           (RECONCILIATION)
-- Compares : GA4 staging sessions + item events vs FCT_GA4_SESSION_ITEM by
--            device type / platform
-- Key      : '<device> / <App|Web>' ('Unknown' when NULL)
--            (fact: labels from DIM_GA4_DEVICE via DEVICE_ID)
-- TTL_CUST : distinct sessions
-- DMD      : view_item events
-- Filters  : same as [1]
-- Fails if : any label differs by more than 5 sessions or 5 view_item events
-- Why      : proves the device key and the view_item counting are correct
-- --------------------------------------------------------------------------
('fct_ga4_session_item', 'JC', 'BY DEVICE', 'RECONCILIATION',
 'Distinct sessions and view_item events by device / platform, last 5 complete days, same joins as DAILY TOTALS. The fact resolves DEVICE_ID through DIM_GA4_DEVICE.',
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
),
e as (
    select session_key, material_id, event_name, is_pdp_view, is_add_to_favorite, is_add_to_cart
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_ITEM_EVENT_JC
    where event_date between dateadd(day, -6, current_date()) and current_date()
),
j as (
    select s.*, m.product_hash, e.event_name, e.is_pdp_view, e.is_add_to_favorite, e.is_add_to_cart
    from s
    left join e on e.session_key = s.session_key
    left join EDW_MARKETING.DBT_INT_MARKETING.INT_GA4_ITEMS__MAPPED_TO_PRODUCTS m on m.material_id = e.material_id
)
select j.device_label as key, count(distinct j.session_key) as ttl_cust, sum(iff(j.event_name = 'view_item', 1, 0)) as dmd
from j
group by 1$$,
$$select coalesce(dv.device_type, 'Unknown') || ' / ' || coalesce(dv.platform, 'Unknown') as key, count(distinct f.session_key) as ttl_cust, coalesce(sum(f.view_item), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM f
left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_DEVICE dv on dv.id = f.device_id
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [4] DUPLICATE GRAIN                                          (INTEGRITY)
-- Compares : 0 vs the number of duplicated session x product combinations
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : duplicated session_key x material_id combinations x 10
--            (NULL material_id counts as one value)
-- DMD      : not used (0)
-- Filters  : fact rows with session_date_id in the last 7 complete days
-- Fails if : at least one combination appears more than once
-- Why      : one row per session and product; a duplicate means the session
--            attributes or the reload delete went wrong
-- --------------------------------------------------------------------------
('fct_ga4_session_item', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'Grain session_key x material_id is unique over the last 7 complete days (NULL material_id grouped as one value). TTL_CUST = duplicated combinations x 10.',
$$select 'DUPLICATE_GRAIN' as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN' as key, count(*) * 10 as ttl_cust, 0 as dmd
from (
    select f.session_key, f.material_id
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM f
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
    group by f.session_key, f.material_id
    having count(*) > 1
) d$$),

-- --------------------------------------------------------------------------
-- [5] ORPHAN KEYS                                              (INTEGRITY)
-- Compares : 0 vs fact rows whose key has no dimension row
-- Key      : 'ORPHAN_GEO_ID' / 'ORPHAN_CHANNEL_ID' / 'ORPHAN_DEVICE_ID' /
--            'ORPHAN_SESSION_DATE_ID'
-- TTL_CUST : orphan rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days; MATERIAL_ID is not checked
--            against DIM_MARKETING_PRODUCT (GA4 style_id fallback hashes are not
--            guaranteed to exist there)
-- Fails if : any key has at least one unmatched row
-- Why      : geo / channel / device dims are built from the same sessions with the
--            same key macros, so an unmatched key is a defect
-- --------------------------------------------------------------------------
('fct_ga4_session_item', 'JC', 'ORPHAN KEYS', 'INTEGRITY',
 'GEO_ID, CHANNEL_ID, DEVICE_ID exist in DIM_GA4_GEOGRAPHY / DIM_GA4_CHANNEL / DIM_GA4_DEVICE and SESSION_DATE_ID exists in DIM_MARKETING_DATE, last 7 complete days. MATERIAL_ID is not checked (style_id fallback hashes may be absent from DIM_MARKETING_PRODUCT). Each key = orphan rows x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('ORPHAN_GEO_ID'), ('ORPHAN_CHANNEL_ID'), ('ORPHAN_DEVICE_ID'), ('ORPHAN_SESSION_DATE_ID')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.geo_id is not null and g.id is null) as orphan_geo_id,
        count_if(f.channel_id is not null and ch.id is null) as orphan_channel_id,
        count_if(f.device_id is not null and dv.id is null) as orphan_device_id,
        count_if(f.session_date_id is not null and dt.id is null) as orphan_session_date_id
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM f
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
('fct_ga4_session_item', 'JC', 'DAYS LOADED LAST 7', 'FRESHNESS',
 'Every one of the last 7 complete days (ending yesterday) has rows in the fact. TTL_CUST = distinct session dates x 10, expected 70.',
$$select 'DAYS_LOADED_LAST_7' as key, 70 as ttl_cust, 0 as dmd$$,
$$select 'DAYS_LOADED_LAST_7' as key, count(distinct f.session_date_id) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM f
where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))$$),

-- --------------------------------------------------------------------------
-- [7] MEASURE SANITY                                           (INTEGRITY)
-- Compares : 0 vs fact rows breaking a measure rule
-- Key      : 'INVALID_ENGAGED_FLAG' / 'NEGATIVE_MEASURES' / 'NULL_KEYS'
-- TTL_CUST : violating rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days
-- Fails if : any rule has at least one violating row
-- Why      : the engaged flag is an IFF 0/1, event counts cannot be negative and
--            every row comes from a keyed session
-- --------------------------------------------------------------------------
('fct_ga4_session_item', 'JC', 'MEASURE SANITY', 'INTEGRITY',
 'ENGAGED_SESSION_FLAG in (0, 1); PDP_VIEWS, ADD_TO_FAVORITE, ADD_TO_CART, VIEW_ITEM not negative; SESSION_KEY, geo / channel / device / date keys and SESSION_ITEM_KEY not NULL. Last 7 complete days. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('INVALID_ENGAGED_FLAG'), ('NEGATIVE_MEASURES'), ('NULL_KEYS')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.engaged_session_flag is null or f.engaged_session_flag not in (0, 1)) as invalid_engaged_flag,
        count_if(least(coalesce(f.pdp_views, 0), coalesce(f.add_to_favorite, 0), coalesce(f.add_to_cart, 0), coalesce(f.view_item, 0)) < 0) as negative_measures,
        count_if(f.session_key is null or f.geo_id is null or f.channel_id is null or f.device_id is null or f.session_date_id is null or f.session_item_key is null) as null_keys
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM f
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (invalid_engaged_flag, negative_measures, null_keys)) v$$),

-- --------------------------------------------------------------------------
-- [8] PLACEHOLDER MEASURES                                     (INTEGRITY)
-- Compares : 0 vs fact rows where a hardcoded placeholder measure is not 0
-- Key      : 'NONZERO_REVENUE' / 'NONZERO_UNIT_SOLD' / 'NONZERO_UNIT_COST' /
--            'NONZERO_VIEW_CART'
-- TTL_CUST : violating rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days
-- Fails if : any placeholder is non-zero on at least one row
-- Why      : the model hardcodes these to 0 (design D45, deprecated)
-- --------------------------------------------------------------------------
('fct_ga4_session_item', 'JC', 'PLACEHOLDER MEASURES', 'INTEGRITY',
 'REVENUE, UNIT_SOLD, UNIT_COST and VIEW_CART are hardcoded 0 in the model (design D45) and must be 0 on every row, last 7 complete days. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('NONZERO_REVENUE'), ('NONZERO_UNIT_SOLD'), ('NONZERO_UNIT_COST'), ('NONZERO_VIEW_CART')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(coalesce(f.revenue, 0) <> 0) as nonzero_revenue,
        count_if(coalesce(f.unit_sold, 0) <> 0) as nonzero_unit_sold,
        count_if(coalesce(f.unit_cost, 0) <> 0) as nonzero_unit_cost,
        count_if(coalesce(f.view_cart, 0) <> 0) as nonzero_view_cart
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_SESSION_ITEM f
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (nonzero_revenue, nonzero_unit_sold, nonzero_unit_cost, nonzero_view_cart)) v$$);
