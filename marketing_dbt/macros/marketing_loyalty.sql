{#-
    Shared body of USP_POPULATE_PASSPORT_MARKETING_LOYALTY / USP_POPULATE_MADEWELL_MARKETING_LOYALTY
    (RPT."PASSPORT MARKETING LOYALTY" / RPT."MADEWELL MARKETING LOYALTY"). Both procedures are identical except for the
    tier codes, the "no tier" code and the brand tables. Legacy quirks are kept on purpose:
      - "August ..." columns repeat the July value (the procedure coalesces the July column into both).
      - month pivots skip fiscal months 1, 3 and 12 (Feb, April and Jan come from separate lookups).
    Calendar: ANALYTICS.TIMESUMMARY / CDP.PUBLIC.TIMESUMMARY -> int_calendar__enriched.
-#}
{% macro marketing_loyalty(weekly_tier, loyalty_tier, marketing, customer, tiers, no_tier, feb_else) %}

{%- set tier_case -%}
    case cs.loyalty_tier {% for name, code in tiers %}when '{{ name }}' then {{ code }} {% endfor %}end
{%- endset -%}

with calendar as (

    select id, date, fiscal_year, fiscal_quarter, fiscal_month, fiscal_week, fiscal_day_of_week, fiscal_day_of_month
    from {{ ref('int_calendar__enriched') }}

),

-- Window: first day of fiscal year FY-2 (FY of the week ending in the last 7 days) through the last completed week end.
window_bounds as (

    select
        (
            select max(id)
            from calendar
            where fiscal_year = (
                select fiscal_year
                from calendar
                where date > current_date - 7
                  and date <= current_date
                  and fiscal_day_of_week = 7
            ) - 2
              and fiscal_day_of_month = 1
              and fiscal_month = 1
        ) as start_date,
        (
            select max(id)
            from calendar
            where date <= current_date
              and fiscal_day_of_week = 7
        ) as end_date

),

in_window as (

    select c.*
    from calendar as c
    cross join window_bounds as w
    where c.id >= w.start_date
      and c.id <= w.end_date

),

month_end_weeks as (

    select fiscal_year, fiscal_month, max(fiscal_week) as week
    from in_window
    group by all

),

quarter_end_weeks as (

    select fiscal_year, fiscal_quarter, max(fiscal_week) as week
    from in_window
    group by all

),

month_prev_weeks as (

    select fiscal_year, fiscal_month, case when max(fiscal_week) - 1 = 0 then 1 else max(fiscal_week) - 1 end as week
    from in_window
    group by all

),

last_week_end_id as (

    select max(id) as id
    from calendar
    where date > current_date() - 7
      and date <= current_date()
      and fiscal_day_of_week = 7

),

month_ly as (

    select c.fiscal_year - 1 as fiscal_year, max(c.fiscal_week) as week
    from calendar as c
    inner join last_week_end_id as l
        on c.id = l.id
    group by all

),

current_week as (

    select max(fiscal_year) - 1 as fiscal_year, max(fiscal_week) - 1 as fiscal_week
    from calendar
    where date <= current_date
      and date >= current_date - 7
      and fiscal_day_of_week = 7

),

prev_week_ly as (

    select
        case when cw.fiscal_week = 0 then cw.fiscal_year - 1 else cw.fiscal_year end as fiscal_year,
        case
            when cw.fiscal_week = 0
                then (select max(fiscal_week) from calendar where fiscal_year = cw.fiscal_year - 1)
            else cw.fiscal_week
        end as week
    from current_week as cw

),

weekly as (

    select mastercustomerid, fiscalyear, fiscalquarter, fiscalmonth, fiscalweek, loyalty_tier
    from {{ ref(weekly_tier) }}

),

loyalty_tier_month as (

    select
        mastercustomerid,
        fiscalyear,
        coalesce("2", {{ no_tier }}) as march_loyalty_tier_year_status,
        coalesce("4", {{ no_tier }}) as may_loyalty_tier_year_status,
        coalesce("5", {{ no_tier }}) as june_loyalty_tier_year_status,
        coalesce("6", {{ no_tier }}) as july_loyalty_tier_year_status,
        coalesce("7", {{ no_tier }}) as august_loyalty_tier_year_status,
        coalesce("8", {{ no_tier }}) as september_loyalty_tier_year_status,
        coalesce("9", {{ no_tier }}) as october_loyalty_tier_year_status,
        coalesce("10", {{ no_tier }}) as november_loyalty_tier_year_status,
        coalesce("11", {{ no_tier }}) as december_loyalty_tier_year_status
    from (
        select cs.mastercustomerid, cs.fiscalyear, cs.fiscalmonth, {{ tier_case }} as loyalty_tier
        from weekly as cs
        where exists (
            select 1 from month_end_weeks as ts
            where ts.week = cs.fiscalweek and ts.fiscal_year = cs.fiscalyear
        )
    )
    pivot (max(loyalty_tier) for fiscalmonth in (2, 4, 5, 6, 7, 8, 9, 10, 11))

),

loyalty_tier_fm_feb as (

    select distinct
        ts.fiscal_year as fiscalyear,
        lt.mastercustomer_id as mastercustomerid,
        case lt.loyalty_tier_year {% for name, code in tiers %}when '{{ name }}' then {{ code }} {% endfor %}{% if feb_else is not none %}else {{ feb_else }} {% endif %}end
            as jan_loyalty_tier_year_status
    from {{ ref(loyalty_tier) }} as lt
    inner join calendar as ts
        on lt.date_key = ts.id

),

loyalty_tier_by_month as (

    select cs.mastercustomerid, cs.fiscalyear, cs.fiscalmonth, {{ tier_case }} as feb_loyalty_tier_year_status
    from weekly as cs
    where exists (
        select 1 from month_end_weeks as ts
        where ts.week = cs.fiscalweek and ts.fiscal_year = cs.fiscalyear
    )

),

loyalty_tier_by_quarter as (

    select cs.mastercustomerid, cs.fiscalyear, cs.fiscalquarter, {{ tier_case }} as april_loyalty_tier_year_status
    from weekly as cs
    where exists (
        select 1 from quarter_end_weeks as ts
        where ts.week = cs.fiscalweek and ts.fiscal_year = cs.fiscalyear
    )

),

loyalty_tier_month_pw as (

    select
        mastercustomerid,
        fiscalyear,
        coalesce("1", {{ no_tier }}) as feb_prev_loyalty_tier_year_status,
        coalesce("2", {{ no_tier }}) as march_prev_loyalty_tier_year_status,
        coalesce("3", {{ no_tier }}) as april_prev_loyalty_tier_year_status,
        coalesce("4", {{ no_tier }}) as may_prev_loyalty_tier_year_status,
        coalesce("5", {{ no_tier }}) as june_prev_loyalty_tier_year_status,
        coalesce("6", {{ no_tier }}) as july_prev_loyalty_tier_year_status,
        coalesce("7", {{ no_tier }}) as august_prev_loyalty_tier_year_status,
        coalesce("8", {{ no_tier }}) as september_prev_loyalty_tier_year_status,
        coalesce("9", {{ no_tier }}) as october_prev_loyalty_tier_year_status,
        coalesce("10", {{ no_tier }}) as november_prev_loyalty_tier_year_status,
        coalesce("11", {{ no_tier }}) as december_prev_loyalty_tier_year_status,
        coalesce("12", {{ no_tier }}) as jan_prev_loyalty_tier_year_status
    from (
        select cs.mastercustomerid, cs.fiscalyear, cs.fiscalmonth, {{ tier_case }} as loyalty_tier
        from weekly as cs
        where exists (
            select 1 from month_prev_weeks as ts
            where ts.week = cs.fiscalweek and ts.fiscal_year = cs.fiscalyear
        )
    )
    pivot (max(loyalty_tier) for fiscalmonth in (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12))

),

loyalty_tier_curr_month_ly as (

    select cs.mastercustomerid, cs.fiscalyear, {{ tier_case }} as curr_loyalty_tier_year_status
    from weekly as cs
    where exists (
        select 1 from month_ly as ts
        where ts.week = cs.fiscalweek and ts.fiscal_year = cs.fiscalyear
    )

),

loyalty_tier_curr_month_pw_ly as (

    select cs.mastercustomerid, cs.fiscalyear, {{ tier_case }} as curr_loyalty_tier_year_status
    from weekly as cs
    where exists (
        select 1 from prev_week_ly as ts
        where ts.week = cs.fiscalweek and ts.fiscal_year = cs.fiscalyear
    )

),

tier_year_week as (

    select distinct
        ts.fiscal_year as fiscalyear,
        ts.fiscal_week as fiscalweek,
        lt.mastercustomer_id as mastercustomerid,
        case lt.loyalty_tier {% for name, code in tiers %}when '{{ name }}' then {{ code }} {% endfor %}else {{ no_tier }} end
            as loyalty_tier_week_status
    from {{ ref(loyalty_tier) }} as lt
    inner join calendar as ts
        on lt.date_key = ts.id

)

select distinct
    t."Loyalty Key" as loyalty_key,
    coalesce(lt.loyalty_tier_week_status, {{ no_tier }}) as loyalty_tier_week_status,
    coalesce(bm.feb_loyalty_tier_year_status, {{ no_tier }}) as feb_loyalty_tier_year_status,
    coalesce(tm.march_loyalty_tier_year_status, {{ no_tier }}) as march_loyalty_tier_year_status,
    coalesce(bq.april_loyalty_tier_year_status, {{ no_tier }}) as april_loyalty_tier_year_status,
    coalesce(tm.may_loyalty_tier_year_status, {{ no_tier }}) as may_loyalty_tier_year_status,
    coalesce(tm.june_loyalty_tier_year_status, {{ no_tier }}) as june_loyalty_tier_year_status,
    coalesce(tm.july_loyalty_tier_year_status, {{ no_tier }}) as july_loyalty_tier_year_status,
    -- Legacy match: the procedure fills August from the July column.
    coalesce(tm.july_loyalty_tier_year_status, {{ no_tier }}) as august_loyalty_tier_year_status,
    coalesce(tm.september_loyalty_tier_year_status, {{ no_tier }}) as september_loyalty_tier_year_status,
    coalesce(tm.october_loyalty_tier_year_status, {{ no_tier }}) as october_loyalty_tier_year_status,
    coalesce(tm.november_loyalty_tier_year_status, {{ no_tier }}) as november_loyalty_tier_year_status,
    coalesce(tm.december_loyalty_tier_year_status, {{ no_tier }}) as december_loyalty_tier_year_status,
    coalesce(feb_tm.jan_loyalty_tier_year_status, {{ no_tier }}) as jan_loyalty_tier_year_status,
    coalesce(tm_ly.curr_loyalty_tier_year_status, {{ no_tier }}) as curr_loyalty_tier_year_status,
    coalesce(tpw.feb_prev_loyalty_tier_year_status, {{ no_tier }}) as feb_prev_loyalty_tier_year_status,
    coalesce(tpw.march_prev_loyalty_tier_year_status, {{ no_tier }}) as march_prev_loyalty_tier_year_status,
    coalesce(tpw.april_prev_loyalty_tier_year_status, {{ no_tier }}) as april_prev_loyalty_tier_year_status,
    coalesce(tpw.may_prev_loyalty_tier_year_status, {{ no_tier }}) as may_prev_loyalty_tier_year_status,
    coalesce(tpw.june_prev_loyalty_tier_year_status, {{ no_tier }}) as june_prev_loyalty_tier_year_status,
    coalesce(tpw.july_prev_loyalty_tier_year_status, {{ no_tier }}) as july_prev_loyalty_tier_year_status,
    -- Legacy match: the procedure fills August Prev from the July Prev column.
    coalesce(tpw.july_prev_loyalty_tier_year_status, {{ no_tier }}) as august_prev_loyalty_tier_year_status,
    coalesce(tpw.september_prev_loyalty_tier_year_status, {{ no_tier }}) as september_prev_loyalty_tier_year_status,
    coalesce(tpw.october_prev_loyalty_tier_year_status, {{ no_tier }}) as october_prev_loyalty_tier_year_status,
    coalesce(tpw.november_prev_loyalty_tier_year_status, {{ no_tier }}) as november_prev_loyalty_tier_year_status,
    coalesce(tpw.december_prev_loyalty_tier_year_status, {{ no_tier }}) as december_prev_loyalty_tier_year_status,
    coalesce(tpw.jan_prev_loyalty_tier_year_status, {{ no_tier }}) as jan_prev_loyalty_tier_year_status,
    coalesce(tpw_ly.curr_loyalty_tier_year_status, {{ no_tier }}) as curr_prev_loyalty_tier_year_status,
    current_timestamp() as last_modified_date
from {{ marketing }} as t
inner join calendar as ts
    on t."Transaction Date Id" = ts.id
inner join {{ ref(customer) }} as tt
    on t."MasterCustomerId" = tt.customer_id
left join tier_year_week as lt
    on ts.fiscal_year = lt.fiscalyear
   and ts.fiscal_week = lt.fiscalweek
   and tt.mastercustomerid = lt.mastercustomerid
left join loyalty_tier_by_month as bm
    on ts.fiscal_year = bm.fiscalyear
   and ts.fiscal_month = bm.fiscalmonth
   and tt.mastercustomerid = bm.mastercustomerid
left join loyalty_tier_by_quarter as bq
    on ts.fiscal_year = bq.fiscalyear
   and ts.fiscal_quarter = bq.fiscalquarter
   and tt.mastercustomerid = bq.mastercustomerid
left join loyalty_tier_month as tm
    on ts.fiscal_year = tm.fiscalyear
   and tt.mastercustomerid = tm.mastercustomerid
left join loyalty_tier_month_pw as tpw
    on ts.fiscal_year = tpw.fiscalyear
   and tt.mastercustomerid = tpw.mastercustomerid
left join loyalty_tier_curr_month_ly as tm_ly
    on ts.fiscal_year = tm_ly.fiscalyear
   and tt.mastercustomerid = tm_ly.mastercustomerid
left join loyalty_tier_curr_month_pw_ly as tpw_ly
    on ts.fiscal_year = tpw_ly.fiscalyear
   and tt.mastercustomerid = tpw_ly.mastercustomerid
left join loyalty_tier_fm_feb as feb_tm
    on ts.fiscal_year = feb_tm.fiscalyear
   and tt.mastercustomerid = feb_tm.mastercustomerid

{% endmacro %}
