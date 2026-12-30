/*
================================================================================
 BVT - J.Crew | File 20: fct_ga4_view_cart (7 checks)
--------------------------------------------------------------------------------
 Business rules mirrored from the model (staging side):
   - grain event_key x material_id (NULL for events without items);
     delete+insert on session_date_id over the last 5 days to yesterday
   - item view_cart events (STG_GA4__FACT_ITEM_EVENT_JC) mapped through
     INT_GA4_ITEMS__MAPPED_TO_PRODUCTS, UNION view_cart events without items
     (STG_GA4__FACT_EVENT_JC EXCEPT the item events), inner joined to keyed
     sessions
   - reconciliation uses the 5-day reload window; freshness / integrity use
     the last 7 complete days (all queries bounded on current_date)
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] DAILY TOTALS                                        (RECONCILIATION)
-- Compares : GA4 staging view_cart events (STG_GA4__FACT_ITEM_EVENT_JC with items,
--            STG_GA4__FACT_EVENT_JC without items) on keyed sessions vs
--            FCT_GA4_VIEW_CART, day by day
-- Key      : session date 'YYYY-MM-DD'
-- TTL_CUST : distinct view_cart events (EVENT_KEY)
-- DMD      : rows (event x product, NULL product for events without items)
-- Filters  : last 5 complete days (current_date - 5 .. yesterday) = the
--            model reload window var('ga4_reload_days') = 5; event_name = 'view_cart'; events without items
--            = FACT_EVENT_JC EXCEPT FACT_ITEM_EVENT_JC; both event sources
--            bounded to event_date current_date - 6 .. today
-- Fails if : any day differs by more than 5 events or 5 rows, or a day exists
--            on only one side
-- Why      : catches view_cart events lost in the EXCEPT / UNION logic and rows
--            multiplied by the material -> product mapping
-- --------------------------------------------------------------------------
('fct_ga4_view_cart', 'JC', 'DAILY TOTALS', 'RECONCILIATION',
 'Distinct view_cart events and event x product rows per session date, last 5 complete days (reload window). Staging mirrors the model: item view_cart events mapped through INT_GA4_ITEMS__MAPPED_TO_PRODUCTS UNION events without items (FACT_EVENT_JC EXCEPT FACT_ITEM_EVENT_JC) with NULL product, both inner joined to keyed sessions.',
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
i as (
    select distinct session_key, event_key, material_id
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_ITEM_EVENT_JC
    where event_name = 'view_cart' and event_date between dateadd(day, -6, current_date()) and current_date()
),
ev as (
    select distinct e.session_key, e.event_key
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_EVENT_JC e
    where e.event_name = 'view_cart' and e.event_date between dateadd(day, -6, current_date()) and current_date()
    except
    select distinct i.session_key, i.event_key
    from i
),
u as (
    select distinct s.session_date, s.channel_label, s.device_label, s.geo_id, s.channel_id, s.device_id, m.product_hash as material_id, i.event_key
    from s
    inner join i on i.session_key = s.session_key
    left join EDW_MARKETING.DBT_INT_MARKETING.INT_GA4_ITEMS__MAPPED_TO_PRODUCTS m on m.material_id = i.material_id
    union
    select distinct s.session_date, s.channel_label, s.device_label, s.geo_id, s.channel_id, s.device_id, null::number as material_id, ev.event_key
    from s
    inner join ev on ev.session_key = s.session_key
)
select to_char(u.session_date, 'YYYY-MM-DD') as key, count(distinct u.event_key) as ttl_cust, count(*) as dmd
from u
group by 1$$,
$$select to_char(to_date(f.session_date_id::varchar, 'YYYYMMDD'), 'YYYY-MM-DD') as key, count(distinct f.event_key) as ttl_cust, count(*) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_VIEW_CART f
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [2] BY CHANNEL                                          (RECONCILIATION)
-- Compares : GA4 staging view_cart events vs FCT_GA4_VIEW_CART by
--            last-touch channel
-- Key      : channel label ('Unknown' when NULL)
--            (fact: label from DIM_GA4_CHANNEL via CHANNEL_ID)
-- TTL_CUST : distinct view_cart events
-- DMD      : rows (event x product)
-- Filters  : same as [1]
-- Fails if : any label differs by more than 5 events or 5 rows
-- Why      : proves the channel key on view_cart rows is correct
-- --------------------------------------------------------------------------
('fct_ga4_view_cart', 'JC', 'BY CHANNEL', 'RECONCILIATION',
 'Distinct view_cart events and rows by channel, last 5 complete days, same logic as DAILY TOTALS. The fact resolves CHANNEL_ID through DIM_GA4_CHANNEL.',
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
i as (
    select distinct session_key, event_key, material_id
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_ITEM_EVENT_JC
    where event_name = 'view_cart' and event_date between dateadd(day, -6, current_date()) and current_date()
),
ev as (
    select distinct e.session_key, e.event_key
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_EVENT_JC e
    where e.event_name = 'view_cart' and e.event_date between dateadd(day, -6, current_date()) and current_date()
    except
    select distinct i.session_key, i.event_key
    from i
),
u as (
    select distinct s.session_date, s.channel_label, s.device_label, s.geo_id, s.channel_id, s.device_id, m.product_hash as material_id, i.event_key
    from s
    inner join i on i.session_key = s.session_key
    left join EDW_MARKETING.DBT_INT_MARKETING.INT_GA4_ITEMS__MAPPED_TO_PRODUCTS m on m.material_id = i.material_id
    union
    select distinct s.session_date, s.channel_label, s.device_label, s.geo_id, s.channel_id, s.device_id, null::number as material_id, ev.event_key
    from s
    inner join ev on ev.session_key = s.session_key
)
select u.channel_label as key, count(distinct u.event_key) as ttl_cust, count(*) as dmd
from u
group by 1$$,
$$select coalesce(ch.session_last_touch_channel, 'Unknown') as key, count(distinct f.event_key) as ttl_cust, count(*) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_VIEW_CART f
left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_CHANNEL ch on ch.id = f.channel_id
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] BY DEVICE                                           (RECONCILIATION)
-- Compares : GA4 staging view_cart events vs FCT_GA4_VIEW_CART by
--            device type / platform
-- Key      : '<device> / <App|Web>' ('Unknown' when NULL)
--            (fact: labels from DIM_GA4_DEVICE via DEVICE_ID)
-- TTL_CUST : distinct view_cart events
-- DMD      : rows (event x product)
-- Filters  : same as [1]
-- Fails if : any label differs by more than 5 events or 5 rows
-- Why      : proves the device key / App-Web platform mapping is correct
-- --------------------------------------------------------------------------
('fct_ga4_view_cart', 'JC', 'BY DEVICE', 'RECONCILIATION',
 'Distinct view_cart events and rows by device / platform, last 5 complete days, same logic as DAILY TOTALS. The fact resolves DEVICE_ID through DIM_GA4_DEVICE.',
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
i as (
    select distinct session_key, event_key, material_id
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_ITEM_EVENT_JC
    where event_name = 'view_cart' and event_date between dateadd(day, -6, current_date()) and current_date()
),
ev as (
    select distinct e.session_key, e.event_key
    from EDW_MARKETING.DBT_STG_GA4.STG_GA4__FACT_EVENT_JC e
    where e.event_name = 'view_cart' and e.event_date between dateadd(day, -6, current_date()) and current_date()
    except
    select distinct i.session_key, i.event_key
    from i
),
u as (
    select distinct s.session_date, s.channel_label, s.device_label, s.geo_id, s.channel_id, s.device_id, m.product_hash as material_id, i.event_key
    from s
    inner join i on i.session_key = s.session_key
    left join EDW_MARKETING.DBT_INT_MARKETING.INT_GA4_ITEMS__MAPPED_TO_PRODUCTS m on m.material_id = i.material_id
    union
    select distinct s.session_date, s.channel_label, s.device_label, s.geo_id, s.channel_id, s.device_id, null::number as material_id, ev.event_key
    from s
    inner join ev on ev.session_key = s.session_key
)
select u.device_label as key, count(distinct u.event_key) as ttl_cust, count(*) as dmd
from u
group by 1$$,
$$select coalesce(dv.device_type, 'Unknown') || ' / ' || coalesce(dv.platform, 'Unknown') as key, count(distinct f.event_key) as ttl_cust, count(*) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_VIEW_CART f
left join EDW_MARKETING.DBT_MARKETING.DIM_GA4_DEVICE dv on dv.id = f.device_id
where f.session_date_id between to_number(to_char(dateadd(day, -5, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [4] DUPLICATE GRAIN                                          (INTEGRITY)
-- Compares : 0 vs the number of duplicated event x product combinations
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : duplicated event_key x material_id combinations x 10
--            (NULL material_id counts as one value)
-- DMD      : not used (0)
-- Filters  : fact rows with session_date_id in the last 7 complete days
-- Fails if : at least one combination appears more than once
-- Why      : one row per view_cart event and product; a duplicate means an event
--            was loaded under two sessions / dates or the reload delete failed
-- --------------------------------------------------------------------------
('fct_ga4_view_cart', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'Grain event_key x material_id is unique over the last 7 complete days (NULL material_id grouped as one value). TTL_CUST = duplicated combinations x 10.',
$$select 'DUPLICATE_GRAIN' as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN' as key, count(*) * 10 as ttl_cust, 0 as dmd
from (
    select f.event_key, f.material_id
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_VIEW_CART f
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
    group by f.event_key, f.material_id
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
--            against DIM_MARKETING_PRODUCT (style_id fallback hashes)
-- Fails if : any key has at least one unmatched row
-- Why      : geo / channel / device dims are built from the same sessions with the
--            same key macros, so an unmatched key is a defect
-- --------------------------------------------------------------------------
('fct_ga4_view_cart', 'JC', 'ORPHAN KEYS', 'INTEGRITY',
 'GEO_ID, CHANNEL_ID, DEVICE_ID exist in DIM_GA4_GEOGRAPHY / DIM_GA4_CHANNEL / DIM_GA4_DEVICE and SESSION_DATE_ID exists in DIM_MARKETING_DATE, last 7 complete days. MATERIAL_ID is not checked. Each key = orphan rows x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('ORPHAN_GEO_ID'), ('ORPHAN_CHANNEL_ID'), ('ORPHAN_DEVICE_ID'), ('ORPHAN_SESSION_DATE_ID')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.geo_id is not null and g.id is null) as orphan_geo_id,
        count_if(f.channel_id is not null and ch.id is null) as orphan_channel_id,
        count_if(f.device_id is not null and dv.id is null) as orphan_device_id,
        count_if(f.session_date_id is not null and dt.id is null) as orphan_session_date_id
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_VIEW_CART f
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
-- Why      : view_cart happens every day on the J.Crew site, so a missing day means
--            the load did not run or lost the day
-- --------------------------------------------------------------------------
('fct_ga4_view_cart', 'JC', 'DAYS LOADED LAST 7', 'FRESHNESS',
 'Every one of the last 7 complete days (ending yesterday) has view_cart rows in the fact. TTL_CUST = distinct session dates x 10, expected 70.',
$$select 'DAYS_LOADED_LAST_7' as key, 70 as ttl_cust, 0 as dmd$$,
$$select 'DAYS_LOADED_LAST_7' as key, count(distinct f.session_date_id) * 10 as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_GA4_VIEW_CART f
where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))$$),

-- --------------------------------------------------------------------------
-- [7] NULL KEYS                                                (INTEGRITY)
-- Compares : 0 vs fact rows with a NULL required key
-- Key      : 'NULL_EVENT_KEY' / 'NULL_KEYS' / 'NULL_VIEW_CART_KEY'
-- TTL_CUST : violating rows x 10
-- DMD      : not used (0)
-- Filters  : fact rows in the last 7 complete days
-- Fails if : any rule has at least one violating row
-- Why      : every row is an event on a keyed session; MATERIAL_ID may be NULL
--            (events without items) and is not checked
-- --------------------------------------------------------------------------
('fct_ga4_view_cart', 'JC', 'NULL KEYS', 'INTEGRITY',
 'EVENT_KEY, geo / channel / device / session date keys and VIEW_CART_KEY not NULL, last 7 complete days. MATERIAL_ID may be NULL for events without items. Each key = violations x 10.',
$$select key, 0 as ttl_cust, 0 as dmd
from (values ('NULL_EVENT_KEY'), ('NULL_KEYS'), ('NULL_VIEW_CART_KEY')) v(key)$$,
$$select v.key, v.ttl_cust * 10 as ttl_cust, 0 as dmd
from (
    select
        count_if(f.event_key is null) as null_event_key,
        count_if(f.geo_id is null or f.channel_id is null or f.device_id is null or f.session_date_id is null) as null_keys,
        count_if(f.view_cart_key is null) as null_view_cart_key
    from EDW_MARKETING.DBT_MARKETING.FCT_GA4_VIEW_CART f
    where f.session_date_id between to_number(to_char(dateadd(day, -7, current_date()), 'YYYYMMDD')) and to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
) x
unpivot (ttl_cust for key in (null_event_key, null_keys, null_view_cart_key)) v$$);
