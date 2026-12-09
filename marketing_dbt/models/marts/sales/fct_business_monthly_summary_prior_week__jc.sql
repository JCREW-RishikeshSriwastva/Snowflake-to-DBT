-- J.Crew and Factory Passport prior-week business summary (USP_POPULATE_MON_BIZ_JC_AGG_PW -> RPT.JC_AGG_DATA_PW).

{% if target.name == 'prod' and var('jc_business_refresh_status_enabled', false) %}
    {% set refresh_status_sql %}
        merge into EDW_MARKETING_PRD.RPT.MARKETING_TABLE_REFRESH_STATUS as target_status
        using (select 'JC_AGG_DATA_PW' as table_name, current_timestamp() as last_altered) as refresh
            on target_status.table_name = refresh.table_name
        when matched then update set last_altered = refresh.last_altered
        when not matched then insert (table_name, last_altered)
            values (refresh.table_name, refresh.last_altered)
    {% endset %}
    {{ config(post_hook=refresh_status_sql) }}
{% endif %}

-- Grain: one row per fiscalyear x fiscalmonth x c_statustypebrandfm x type x brand x loyalty_tier x
-- factpricetype_bitmask x period.
with calendar as (

    select * from {{ ref('int_calendar__enriched') }}

),

-- Last completed fiscal week end (latest fiscal day 7 before today); moves forward every week.
last_completed_week as (

    select max(id) as end_date_id
    from calendar
    where to_date(date) = last_completed_week_end_date

),

-- Fiscal week ending in the last 7 days (each attribute takes its own MAX, as the procedure's separate lookups do).
current_week as (

    select
        max(fiscal_week) as fiscal_week,
        max(fiscal_month) as fiscal_month,
        max(fiscal_quarter) as fiscal_quarter,
        max(fiscal_year) as fiscal_year,
        max(fiscal_year) - 1 as ly_fiscal_year
    from calendar
    where to_date(date) <= current_date()
      and to_date(date) >= current_date() - 7
      and fiscal_day_of_week = 7

),

fiscal_month_ends as (

    select
        fiscal_year,
        fiscal_month,
        min(fiscal_week) as first_fiscal_week,
        max(fiscal_week) as last_fiscal_week
    from calendar
    cross join last_completed_week as lw
    where id <= lw.end_date_id
    group by fiscal_year, fiscal_month

),

-- The first week uses the regular summary. Interior weeks use a prior-year week cutoff.
current_period as (

    select
        cw.*,
        coalesce(cw.fiscal_week = me.first_fiscal_week, false) as is_first_week,
        cw.fiscal_week is distinct from me.first_fiscal_week
            and cw.fiscal_week is distinct from me.last_fiscal_week as use_partial_ly
    from current_week as cw
    left join fiscal_month_ends as me
        on me.fiscal_year = cw.fiscal_year
       and me.fiscal_month = cw.fiscal_month

),

report_months as (

    select row_number() over (order by seq4()) as report_month
    from table(generator(rowcount => 12))

),

-- 1 = month to date, 2 = quarter to date, 3 = year to date.
periods as (

    select column1 as period from values (1), (2), (3)

),

-- Price-type sets (procedure priceCombos): 1 F, 2 P, 3 M, 4 F+P, 5 P+M, 6 F+M, 7 F+P+M.
price_type_sets as (

    select column1 as factpricetype_bitmask, column2 as price_type
    from values (1, 1), (2, 2), (3, 3), (4, 1), (4, 2), (5, 2), (5, 3), (6, 1), (6, 3), (7, 1), (7, 2), (7, 3)

),

channel_types as (

    select column1 as type from values (1), (2), (3)

),

-- For every report period, drop the last eligible fiscal week as in the procedure.
prior_week_cutoffs as (

    select
        c.fiscal_year,
        m.report_month,
        p.period,
        max(c.fiscal_week) - 1 as prior_week
    from calendar as c
    inner join report_months as m
        on c.fiscal_month <= m.report_month
    inner join periods as p
        on p.period = 3
        or (p.period = 2 and c.fiscal_quarter = ceil(m.report_month / 3))
        or (p.period = 1 and c.fiscal_month = m.report_month)
    where c.date <= current_date()
      and c.fiscal_day_of_week = 7
    group by c.fiscal_year, m.report_month, p.period

),

-- Customer-week rollup of the transaction fact with every loyalty tier column the report months need.
-- The loyalty join can fan out (several status rows per loyalty key); revenue is summed across it, as in legacy.
base as (

    select
        t.master_customer_key,
        t.status_type_brand_fiscal_month as status_type_fiscal_month,
        t.status_type_brand_fiscal_quarter as status_type_fiscal_quarter,
        t.status_type_brand_fiscal_year as status_type_fiscal_year,
        t.brand,
        t.channel,
        t.price_type,
        d.fiscal_year,
        d.fiscal_quarter,
        d.fiscal_month,
        d.fiscal_week,
        l.feb_prev_loyalty_tier_year_status,
        l.march_prev_loyalty_tier_year_status,
        l.april_prev_loyalty_tier_year_status,
        l.may_prev_loyalty_tier_year_status,
        l.june_prev_loyalty_tier_year_status,
        l.july_prev_loyalty_tier_year_status,
        l.august_prev_loyalty_tier_year_status,
        l.september_prev_loyalty_tier_year_status,
        l.october_prev_loyalty_tier_year_status,
        l.november_prev_loyalty_tier_year_status,
        l.december_prev_loyalty_tier_year_status,
        l.jan_prev_loyalty_tier_year_status,
        l.curr_prev_loyalty_tier_year_status,
        sum(t.sale_revenue) as sale_revenue
    from {{ ref('fct_transaction_business__jc') }} as t
    inner join {{ ref('fct_marketing_loyalty__jc') }} as l
        on l.loyalty_key = t.loyalty_key
    inner join {{ ref('dim_marketing_date') }} as d
        on d.id = t.transaction_date
       and d.fiscal_year >= {{ var('marketing_fact_start_fiscal_year') }}
    inner join last_completed_week as lw
        on d.id <= lw.end_date_id
    group by all

),

-- Historical and current report periods through the week before each period cutoff.
monthly as (

    select
        b.fiscal_year as fiscalyear,
        pw.report_month as fiscalmonth,
        case pw.period
            when 1 then b.status_type_fiscal_month
            when 2 then b.status_type_fiscal_quarter
            else b.status_type_fiscal_year
        end as c_statustypebrandfm,
        ct.type,
        b.brand,
        -- FM1 = Feb ... FM12 = Jan.
        case pw.report_month
            when 1 then b.feb_prev_loyalty_tier_year_status
            when 2 then b.march_prev_loyalty_tier_year_status
            when 3 then b.april_prev_loyalty_tier_year_status
            when 4 then b.may_prev_loyalty_tier_year_status
            when 5 then b.june_prev_loyalty_tier_year_status
            when 6 then b.july_prev_loyalty_tier_year_status
            when 7 then b.august_prev_loyalty_tier_year_status
            when 8 then b.september_prev_loyalty_tier_year_status
            when 9 then b.october_prev_loyalty_tier_year_status
            when 10 then b.november_prev_loyalty_tier_year_status
            when 11 then b.december_prev_loyalty_tier_year_status
            when 12 then b.jan_prev_loyalty_tier_year_status
        end as loyalty_tier,
        ps.factpricetype_bitmask,
        pw.period,
        count(distinct b.master_customer_key)::number(38, 0) as cust_count,
        sum(b.sale_revenue)::number(38, 0) as dmd
    from base as b
    inner join prior_week_cutoffs as pw
        on pw.fiscal_year = b.fiscal_year
       and b.fiscal_month <= pw.report_month
       and b.fiscal_week <= pw.prior_week
       and (pw.period = 3
            or (pw.period = 2 and b.fiscal_quarter = ceil(pw.report_month / 3))
            or (pw.period = 1 and b.fiscal_month = pw.report_month))
    inner join price_type_sets as ps
        on ps.price_type = b.price_type
    inner join channel_types as ct
        on ct.type = 3 or ct.type = b.channel
    group by all

),

-- Interior-week comparisons use the current previous loyalty tier and stop before the latest fiscal week.
partial_month_ly as (

    select
        b.fiscal_year as fiscalyear,
        cp.fiscal_month as fiscalmonth,
        case p.period
            when 1 then b.status_type_fiscal_month
            when 2 then b.status_type_fiscal_quarter
            else b.status_type_fiscal_year
        end as c_statustypebrandfm,
        ct.type,
        b.brand,
        b.curr_prev_loyalty_tier_year_status as loyalty_tier,
        ps.factpricetype_bitmask,
        p.period,
        count(distinct b.master_customer_key)::number(38, 0) as cust_count,
        sum(b.sale_revenue)::number(38, 0) as dmd
    from base as b
    inner join current_period as cp
        on cp.use_partial_ly
       and b.fiscal_year = cp.ly_fiscal_year
       and b.fiscal_week < cp.fiscal_week
    inner join periods as p
        on p.period = 3
        or (p.period = 2 and b.fiscal_quarter = cp.fiscal_quarter)
        or (p.period = 1 and b.fiscal_month = cp.fiscal_month)
    inner join price_type_sets as ps
        on ps.price_type = b.price_type
    inner join channel_types as ct
        on ct.type = 3 or ct.type = b.channel
    group by all

),

-- Procedure INSERT OVERWRITE: this year joined to last year (INNER).
with_last_year as (

    select
        cy.*,
        ly.cust_count as ly_cust_count,
        ly.dmd as ly_dmd
    from monthly as cy
    inner join monthly as ly
        on cy.c_statustypebrandfm = ly.c_statustypebrandfm
       and cy.fiscalyear = ly.fiscalyear + 1
       and cy.fiscalmonth = ly.fiscalmonth
       and cy.period = ly.period
       and cy.type = ly.type
       and cy.brand = ly.brand
       and cy.factpricetype_bitmask = ly.factpricetype_bitmask
       and cy.loyalty_tier = ly.loyalty_tier

),

-- On the first fiscal week, replace this month with the previous month from the regular summary.
-- The same-year rule leaves fiscal month 1 without rollover rows, as in the procedure.
first_week_rollover as (

    select
        s.fiscalyear,
        cp.fiscal_month as fiscalmonth,
        s.c_statustypebrandfm,
        s.type,
        s.brand,
        s.loyalty_tier,
        s.factpricetype_bitmask,
        s.period,
        s.cust_count,
        s.dmd,
        s.ly_cust_count,
        s.ly_dmd
    from {{ ref('fct_business_monthly_summary__jc') }} as s
    inner join current_period as cp
        on cp.is_first_week
       and s.fiscalyear = cp.fiscal_year
       and s.fiscalmonth = cp.fiscal_month - 1

),

-- Legacy match: the reset UPDATE joins the REGULAR procedure's LY work table (not the prior-week one), so it only
-- fires when that table has rows. Whenever this model's partial branch runs, the regular procedure's partial branch
-- also ran earlier that day (its condition is weaker) and rebuilt the table from LY weeks <= current week.
-- Recompute that row-existence check here instead of reading the work table.
regular_ly_availability as (

    select count(*) > 0 as reset_ly
    from base as b
    inner join current_period as cp
        on cp.use_partial_ly
       and b.fiscal_year = cp.ly_fiscal_year
       and b.fiscal_week <= cp.fiscal_week
    inner join price_type_sets as ps
        on ps.price_type = b.price_type

),

patch as (

    select cp.fiscal_month, cp.fiscal_year, cp.is_first_week, cp.use_partial_ly, ra.reset_ly
    from current_period as cp
    cross join regular_ly_availability as ra

),

untouched as (

    select w.*
    from with_last_year as w
    cross join patch as pt
    where not (
        (pt.is_first_week or pt.use_partial_ly)
        and w.fiscalyear = pt.fiscal_year
        and w.fiscalmonth = pt.fiscal_month
    )

),

-- The partial LY merge keeps unmatched comparison measures unless the regular LY reset fired.
-- A prior-year-only match still inserts a row with null current-year measures.
patched as (

    select
        coalesce(w.fiscalyear, ly.fiscalyear + 1) as fiscalyear,
        coalesce(w.fiscalmonth, ly.fiscalmonth) as fiscalmonth,
        coalesce(w.c_statustypebrandfm, ly.c_statustypebrandfm) as c_statustypebrandfm,
        coalesce(w.type, ly.type) as type,
        coalesce(w.brand, ly.brand) as brand,
        coalesce(w.loyalty_tier, ly.loyalty_tier) as loyalty_tier,
        coalesce(w.factpricetype_bitmask, ly.factpricetype_bitmask) as factpricetype_bitmask,
        coalesce(w.period, ly.period) as period,
        w.cust_count,
        w.dmd,
        case when ly.fiscalyear is not null then ly.cust_count when not w.reset_ly then w.ly_cust_count end as ly_cust_count,
        case when ly.fiscalyear is not null then ly.dmd when not w.reset_ly then w.ly_dmd end as ly_dmd
    from (
        select w.*, pt.reset_ly
        from with_last_year as w
        inner join patch as pt
            on pt.use_partial_ly
           and w.fiscalyear = pt.fiscal_year
           and w.fiscalmonth = pt.fiscal_month
    ) as w
    full outer join partial_month_ly as ly
        on w.c_statustypebrandfm = ly.c_statustypebrandfm
       and w.fiscalyear = ly.fiscalyear + 1
       and w.fiscalmonth = ly.fiscalmonth
       and w.period = ly.period
       and w.type = ly.type
       and w.brand = ly.brand
       and w.factpricetype_bitmask = ly.factpricetype_bitmask
       and w.loyalty_tier = ly.loyalty_tier

),

unioned as (

    select * from untouched
    union all
    select * from patched
    union all
    select * from first_week_rollover

)

select
    fiscalyear::number(4, 0) as fiscalyear,
    fiscalmonth::number(2, 0) as fiscalmonth,
    c_statustypebrandfm::number(5, 0) as c_statustypebrandfm,
    type::number(1, 0) as type,
    brand::number(2, 0) as brand,
    loyalty_tier::number(5, 0) as loyalty_tier,
    factpricetype_bitmask::number(1, 0) as factpricetype_bitmask,
    period::number(2, 0) as period,
    cust_count,
    dmd,
    ly_cust_count,
    ly_dmd,
    1::number(1, 0) as prior_week_flag
from unioned
