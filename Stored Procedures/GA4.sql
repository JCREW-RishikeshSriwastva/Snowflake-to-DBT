CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_GA4()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
declare
    session_date_start number(8,0);
    session_date_end number(8,0);

begin
    session_date_start := (
        select
        to_number(to_char(min(event_date) - 1, ''YYYYMMDD''))
        from
        prod_datastore.ga4.fact_event_jc
        where updated_at::date = current_date::date
    );

    session_date_end := (
        select
        to_number(to_char(max(event_date), ''YYYYMMDD''))
        from
        prod_datastore.ga4.fact_event_jc
        where updated_at::date = current_date::date
    );

    delete from rpt."fact GA4" where session_date_id >= :session_date_start and session_date_id <= :session_date_end;

    insert into rpt."fact GA4"
    (
        "geo id",
        "channel id",
        "device id",
        SESSION_KEY,
        ENGAGED_SESSION_FLAG,
        MATERIAL_ID,
        SESSION_DATE_ID,
        PDP_VIEWS,
        ADD_TO_FAVORITE,
        ADD_TO_CART,
        VIEW_ITEM,
        REVENUE,
        UNIT_SOLD,
        UNIT_COST,
        VIEW_CART
    )
    with dim_product as
    (
        select distinct
        material_id,
        division_name,
        style_id
        from
        prod_datastore.ga4.dim_item_jc
    ),
    
    dim_item as
    (
        select
        distinct
        ABS(TO_NUMBER(HASH(
                IFNULL(TO_VARCHAR(coalesce(ps.PARENTPRODUCTID, ip.style_id)), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_CONSTRUCTION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_LABEL), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(
                    CASE WHEN ps.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END
                ), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_MERCHFIT), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_OCCASION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_PATTERN), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_PRICEPOSITION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.BRANDNAME), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.DESCRIPTION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_SUSTAINABILITY), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.color), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.imageurl), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level1name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level2name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level3name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level4name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level5name), '''')
        ))) as id,
        material_id,
        from
        prod_datastore.ga4.dim_item_jc ip
        left join cdp_jc.public.productsummary ps on ip.material_id = ps.id
        left join cdp_jc.public.productcategoryxref px ON px.productid = ps.id
        left join cdp_jc.public.productcategorysummary pcs ON pcs.Id = px.productcategoryid
    ),
    
    session_summary as
    (
        select
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(geo_city), '''') || 
                    ifnull(to_varchar(geo_metro), '''') || 
                    ifnull(to_varchar(geo_region), '''') || 
                    ifnull(to_varchar(geo_country), '''') || 
                    ifnull(to_varchar(geo_continent), '''')
                )
            )
        )as "geo id",
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(session_source), ''''), 
                    ifnull(to_varchar(session_medium), ''''), 
                    ifnull(to_varchar(marketing_channel_source), '''')
                )
            )
        )as "channel id",
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(device), ''''), 
                    ifnull(to_varchar(case when ds.is_app = true then ''App'' else ''Web'' end), '''')
                )
            )
        )as "device id",
        ds.session_key,
        di.id as material_id,
        ts.id as session_date_id,
        sum(case when is_pdp_view = true then 1 else 0 end) as pdp_views,
        sum(case when is_add_to_favorite = true then 1 else 0 end) as add_to_favorite,
        sum(case when is_add_to_cart = true then 1 else 0 end) as add_to_cart,
        0 as view_cart,
        case when is_engaged_session = true then 1 else 0 end as engaged_session_flag,
        sum(case when event_name = ''view_item'' then 1 else 0 end) as view_item,
        0 as revenue,
        0 as unit_sold,
        0 as unit_cost
        from
        prod_datastore.ga4.dim_session_jc ds
        join cdp.public.timesummary ts on ds.session_date = ts.dateinunix::date and ts.id >= :session_date_start
        left join prod_datastore.ga4.fact_item_event_jc fe on ds.session_key = fe.session_key
        left join dim_item di on fe.material_id = di.material_id
        group by all
    ),
    
    final_intermmediate as
    (
        select * from session_summary
    )
    
    select
    "geo id",
    "channel id",
    "device id",
    session_key,
    engaged_session_flag,
    material_id,
    session_date_id,
    sum(pdp_views) as pdp_views,
    sum(add_to_favorite) as add_to_favorite,
    sum(add_to_cart) as add_to_cart,
    sum(view_item) as view_item,
    sum(revenue) as revenue,
    sum(unit_sold) as unit_sold,
    sum(unit_cost) as unit_cost,
    0 as view_cart
    from
    final_intermmediate
    group by all;

    ----------------- Fact Marketing Channel ----------------------------------

    delete from rpt."Fact Agg - Marketing Channel" where session_date_id >= :session_date_start and session_date_id <= :session_date_end;

    insert into rpt."Fact Agg - Marketing Channel"
    (
        "geo id",
        "channel id",
        "device id",
        SESSION_DATE_ID,
        SESSION_COUNT,
        ENGAGED_SESSION,
        COUNT_DISTINCT_USER,
        TOTAL_PAGE_VIEWS,
        LOGIN,
        WELCOME,
        PDP_VIEWS,
        SEARCH_RESULTS_VIEWS,
        VIEW_ITEM,
        SELECT_ITEM,
        ADD_TO_CART,
        REMOVE_FROM_CART,
        VIEW_CART,
        ADD_TO_FAVORITE,
        REMOVE_FROM_FAVORITE,
        NUMBER_OF_TRANSACTIONS,
        REVENUE,
        UNIT_COST,
        UNITS_SOLD
    )
    with intermmediate_result as
    (
        select
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(geo_city), '''') || 
                    ifnull(to_varchar(geo_metro), '''') || 
                    ifnull(to_varchar(geo_region), '''') || 
                    ifnull(to_varchar(geo_country), '''') || 
                    ifnull(to_varchar(geo_continent), '''')
                )
            )
        )as "geo id",
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(session_source), ''''), 
                    ifnull(to_varchar(session_medium), ''''), 
                    ifnull(to_varchar(marketing_channel_source), '''')
                )
            )
        )as "channel id",
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(device), ''''), 
                    ifnull(to_varchar(case when is_app = true then ''App'' else ''Web'' end), '''')
                )
            )
        )as "device id",
        ts.id as session_date_id,
        fs.session_key,
        case when is_engaged_session = true then 1 else 0 end as engaged_session_flag,
        fs.user_id,
        sum(total_page_views) as total_page_views,
        sum(login) as login,
        sum(welcome) as welcome,
        sum(pdp_views) as pdp_views,
        sum(search_results_views) as search_results_views,
        sum(view_item) as view_item,
        sum(select_item) as select_item,
        sum(add_to_cart) as add_to_cart,
        sum(remove_from_cart) as remove_from_cart,
        sum(view_cart) as view_cart,
        sum(add_to_favorite) as add_to_favorite,
        sum(remove_from_favorite) as remove_from_favorite,
        0 as number_of_transactions,
        0 as revenue,
        0 as unit_cost,
        0 as units_sold
        from
        prod_datastore.ga4.dim_session_jc ds
        join cdp_jc.public.timesummary ts on ds.session_date = ts.dateinunix::date and ts.id >= :session_date_start
        left join prod_datastore.ga4.fact_session_jc fs on ds.session_key = fs.session_key
        group by all
    )
    
    select
    "geo id",
    "channel id",
    "device id",
    session_date_id,
    count(distinct session_key) as session_count,
    count(distinct case when engaged_session_flag = 1 then session_key end) as engaged_session,
    count(distinct case when user_id is not null then user_id end) as count_distinct_user,
    sum(total_page_views) as total_page_views,
    sum(login) as login,
    sum(welcome) as welcome,
    sum(pdp_views) as pdp_views,
    sum(search_results_views) as search_results_views,
    sum(view_item) as view_item,
    sum(select_item) as select_item,
    sum(add_to_cart) as add_to_cart,
    sum(remove_from_cart) as remove_from_cart,
    sum(view_cart) as view_cart,
    sum(add_to_favorite) as add_to_favorite,
    sum(remove_from_favorite) as remove_from_favorite,
    sum(number_of_transactions) as number_of_transactions,
    sum(revenue) as revenue,
    sum(unit_cost) as unit_cost,
    sum(units_sold) as units_sold
    from
    intermmediate_result
    group by all;

    --------------------------- Fact Item Performance -----------------------------------

    delete from rpt."Fact Agg - Item Performance" where event_date_id >= :session_date_start and event_date_id <= :session_date_end;
    

    insert into rpt."Fact Agg - Item Performance"
    (
        MATERIAL_ID,
        EVENT_DATE_ID,
        UNITS_SOLD,
        REVENUE,
        COST,
        CART_ADDITIONS,
        PDP_VIEWS,
        WISHLIST_ADDS,
        VIEW_ITEM
    )
    with cte as
    (
        select distinct
        material_id,
        division_name,
        style_id
        from
        prod_datastore.ga4.dim_item_jc
    ),
    
    intermmediate_result as
    (
        select
        ABS(TO_NUMBER(HASH(
                IFNULL(TO_VARCHAR(coalesce(ps.PARENTPRODUCTID, ip.style_id)), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_CONSTRUCTION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_LABEL), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(
                    CASE WHEN ps.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END
                ), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_MERCHFIT), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_OCCASION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_PATTERN), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_PRICEPOSITION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.BRANDNAME), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.DESCRIPTION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_SUSTAINABILITY), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.color), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.imageurl), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level1name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level2name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level3name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level4name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level5name), '''')
        ))) as material_id,
        ts.id as event_date_id,
        0 as units_sold,
        0 as revenue,
        0 as cost,
        sum(cart_additions) as cart_additions,
        sum(pdp_views) as pdp_views,
        sum(wishlist_adds) as wishlist_adds,
        0 as view_item
        from
        prod_datastore.ga4.item_performance_jc ip
        join cdp.public.timesummary ts on ip.event_date = ts.dateinunix::date and ts.id >= :session_date_start
        left join cdp_jc.public.productsummary ps on ip.material_id = ps.id
        left join cte as ct on ps.id = ct.material_id
        left join cdp_jc.public.productcategoryxref px ON px.productid = ps.id
        left join cdp_jc.public.productcategorysummary pcs ON pcs.Id = px.productcategoryid
        group by all

        union

        select
        material_id,
        session_date_id as event_date,
        0 as units_sold,
        0 as revenue,
        0 as cost,
        0 as cart_additions,
        0 as pdp_views,
        0 as wishlist_adds,
        sum(view_item) as view_item
        from
        rpt."fact GA4"
        where session_date_id >= :session_date_start
        group by all
    )
    
    select
    material_id,
    event_date_id,
    sum(units_sold) as units_sold,
    sum(revenue) as revenue,
    sum(cost) as cost,
    sum(cart_additions) as cart_additions,
    sum(pdp_views) as pdp_views,
    sum(wishlist_adds) as wishlist_adds,
    sum(view_item) as view_item
    from
    intermmediate_result
    group by all;

    --------------------------------- Fact view cart -----------------------------------------------------

    delete from rpt."fact GA4 View Cart" where session_date_id >= :session_date_start and session_date_id <= :session_date_end;
    

    insert into rpt."fact GA4 View Cart"
    (
        "geo id",
        "channel id",
        "device id",
        MATERIAL_ID,
        SESSION_DATE_ID,
        EVENT_KEY
    )
    with cte as
    (
        select
        *
        from
        (
            select 
            distinct
            abs(
                to_number(
                    hash(
                        ifnull(to_varchar(geo_city), '''') || 
                        ifnull(to_varchar(geo_metro), '''') || 
                        ifnull(to_varchar(geo_region), '''') || 
                        ifnull(to_varchar(geo_country), '''') || 
                        ifnull(to_varchar(geo_continent), '''')
                    )
                )
            ) as "geo id",
            abs(
                to_number(
                    hash(
                        ifnull(to_varchar(session_source), ''''), 
                        ifnull(to_varchar(session_medium), ''''), 
                        ifnull(to_varchar(marketing_channel_source), '''')
                    )
                )
            ) as "channel id",
            abs(
                to_number(
                    hash(
                        ifnull(to_varchar(device), ''''), 
                        ifnull(to_varchar(case when ds.is_app = true then ''App'' else ''Web'' end), '''')
                    )
                )
            ) as "device id",
            ds.session_key,
            transaction_id,
            case when is_engaged_session = true then 1 else 0 end as engaged_session_flag
            from prod_datastore.ga4.dim_session_jc ds
            join cdp.public.timesummary ts 
                on ds.session_date = ts.dateinunix::date and ts.id >= :session_date_start
            join prod_datastore.ga4.fact_item_transaction_jc t
                on ds.session_key = t.session_key
                and transaction_id is not null
        ) t
        qualify row_number() over(partition by transaction_id order by transaction_id) = 1
    ),
    
    dim_product as
    (
        select distinct
        material_id,
        division_name,
        style_id
        from
        prod_datastore.ga4.dim_item_jc
    ),
    
    dim_item as
    (
        select
        distinct
        ABS(TO_NUMBER(HASH(
                IFNULL(TO_VARCHAR(coalesce(ps.PARENTPRODUCTID, ip.style_id)), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_CONSTRUCTION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_LABEL), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(
                    CASE WHEN ps.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END
                ), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_MERCHFIT), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_OCCASION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_PATTERN), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_PRICEPOSITION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.BRANDNAME), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.DESCRIPTION), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.C_SUSTAINABILITY), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.color), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(ps.imageurl), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level1name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level2name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level3name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level4name), '''') || ''|'' ||
                IFNULL(TO_VARCHAR(pcs.level5name), '''')
        ))) as id,
        material_id,
        from
        prod_datastore.ga4.dim_item_jc ip
        left join cdp_jc.public.productsummary ps on ip.material_id = ps.id
        left join cdp_jc.public.productcategoryxref px ON px.productid = ps.id
        left join cdp_jc.public.productcategorysummary pcs ON pcs.Id = px.productcategoryid
    ),
    
    view_cart_without_product as
    (
        select distinct session_key, event_key from prod_datastore.ga4.fact_event_jc
        join cdp.public.timesummary ts on event_date::date = dateinunix::date and ts.id >= :session_date_start
        where event_name = ''view_cart''
        
        except
        
        select distinct session_key, event_key from prod_datastore.ga4.fact_item_event_jc
        join cdp.public.timesummary ts on event_date::date = dateinunix::date and ts.id >= :session_date_start
        where event_name = ''view_cart''
    )
    
    select
    distinct
    abs(
        to_number(
            hash(
                ifnull(to_varchar(geo_city), '''') || 
                ifnull(to_varchar(geo_metro), '''') || 
                ifnull(to_varchar(geo_region), '''') || 
                ifnull(to_varchar(geo_country), '''') || 
                ifnull(to_varchar(geo_continent), '''')
            )
        )
    )as "geo id",
    abs(
        to_number(
            hash(
                ifnull(to_varchar(session_source), ''''), 
                ifnull(to_varchar(session_medium), ''''), 
                ifnull(to_varchar(marketing_channel_source), '''')
            )
        )
    )as "channel id",
    abs(
        to_number(
            hash(
                ifnull(to_varchar(device), ''''), 
                ifnull(to_varchar(case when ds.is_app = true then ''App'' else ''Web'' end), '''')
            )
        )
    )as "device id",
    di.id as material_id,
    ts.id as session_date_id,
    event_key
    from
    prod_datastore.ga4.dim_session_jc ds
    join cdp.public.timesummary ts on ds.session_date = ts.dateinunix::date and ts.id >= :session_date_start
    join prod_datastore.ga4.fact_item_event_jc fe on ds.session_key = fe.session_key and event_name = ''view_cart''
    left join dim_item di on fe.material_id = di.material_id
    group by all
    
    
    union
    
    select
    distinct
    abs(
        to_number(
            hash(
                ifnull(to_varchar(ds.geo_city), '''') || 
                ifnull(to_varchar(ds.geo_metro), '''') || 
                ifnull(to_varchar(ds.geo_region), '''') || 
                ifnull(to_varchar(ds.geo_country), '''') || 
                ifnull(to_varchar(ds.geo_continent), '''')
            )
        )
    )as "geo id",
    abs(
        to_number(
            hash(
                ifnull(to_varchar(ds.session_source), ''''), 
                ifnull(to_varchar(ds.session_medium), ''''), 
                ifnull(to_varchar(ds.marketing_channel_source), '''')
            )
        )
    )as "channel id",
    abs(
        to_number(
            hash(
                ifnull(to_varchar(ds.device), ''''), 
                ifnull(to_varchar(case when ds.is_app = true then ''App'' else ''Web'' end), '''')
            )
        )
    )as "device id",
    null as material_id,
    ts.id as session_date_id,
    fe.event_key
    from
    prod_datastore.ga4.dim_session_jc ds
    join cdp.public.timesummary ts on ds.session_date = ts.dateinunix::date and ts.id >= :session_date_start
    join prod_datastore.ga4.fact_event_jc fe on ds.session_key = fe.session_key and event_name = ''view_cart''
    join view_cart_without_product vp on vp.session_key = fe.session_key and vp.event_key = fe.event_key;
    
    
    create or replace table rpt."Dim Geographic"
    as
    select distinct
        geo_city as "GA: City(IP)",
        geo_metro as "GA: Metro(IP)",
        geo_region as "GA: Region(IP)",
        geo_country as "GA: Country(IP)",
        geo_continent as "GA: Continent(IP)",
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(geo_city), '''') || 
                    ifnull(to_varchar(geo_metro), '''') || 
                    ifnull(to_varchar(geo_region), '''') || 
                    ifnull(to_varchar(geo_country), '''') || 
                    ifnull(to_varchar(geo_continent), '''')
                )
            )
        ) as id
    from prod_datastore.ga4.dim_session_jc;
    
    -----------------Dim Channel-------------------------------
    
    create or replace table rpt."Dim Channel"
    as
    select distinct
        session_source  as "GA: Session Source",
        session_medium as "GA: Session Medium",
        marketing_channel_source as "GA: Session Last Touch Channel",
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(session_source), ''''), 
                    ifnull(to_varchar(session_medium), ''''), 
                    ifnull(to_varchar(marketing_channel_source), '''')
                )
            )
        ) as id
    from prod_datastore.ga4.dim_session_jc;
    
    
    ---------------- Dim Device---------------------------------
    
    create or replace table rpt."Dim Device"
    as
    select distinct
        device as "GA: Device Type",
        case when is_app = true then ''App'' else ''Web'' end as "GA: Platform",
        abs(
            to_number(
                hash(
                    ifnull(to_varchar(device), ''''), 
                    ifnull(to_varchar(case when is_app = true then ''App'' else ''Web'' end), '''')
                )
            )
        )as id
    from prod_datastore.ga4.dim_session_jc;
end;
';