-- Loyalty sign-up attributes per J.Crew/Factory master customer (customer_summary / CUSTOMERSUMMARY CTEs of
-- Adhoc Customer.sql and Adhoc_Transaction.sql): online enrollment (Direct, bot-filtered sign-up date) else
-- active retail loyalty member (Retail). Grain: one row per CDP_JC CUSTOMERSUMMARY master customer.
with customersummary as (

    select * from {{ ref('stg_cdp_jc__customersummary') }}

),

active_loyalty_customers as (

    select l.*
    from {{ ref('stg_loyalty_jc__customers') }} as l
    where l.status = 'active'
      and not exists (select 1 from {{ ref('stg_loyalty_jc__delete') }} as d where d.loyalty_customer_id = l.loyalty_customer_id)
      and not exists (select 1 from {{ ref('stg_loyalty_jc__merge') }} as m where m.victim_loyalty_customer_id = l.loyalty_customer_id)
    qualify max(date(l.record_created_date)) over (partition by l.external_customer_id) = date(l.record_created_date)

),

customer as (

    select id, c_loyaltyid from {{ ref('stg_cdp_jc__customer') }}

),

mastercustomer as (

    select mastercustomerid, customerid from {{ ref('stg_cdp_jc__mastercustomer') }}

),

calendar as (

    select * from {{ ref('int_calendar__enriched') }}

),

windows as (

    select * from {{ ref('int_calendar__fiscal_windows') }}

),

loyalty_signups as (

    select distinct
        l.loyalty_customer_id,
        l.external_customer_id,
        l.email,
        l.enrolled_at,
        l.channel,
        {{ jcfa_loyalty_brand('l.brand') }} as brand,
        cal.fiscal_year,
        cal.fiscal_week,
        mc.mastercustomerid
    from active_loyalty_customers as l
    left join customer as c
        on c.c_loyaltyid = l.external_customer_id
    left join mastercustomer as mc
        on mc.customerid = c.id
    inner join calendar as cal
        on cal.date = date(l.enrolled_at)
    cross join windows as w
    where cal.fiscal_year >= {{ var('loyalty_snapshot_start_fiscal_year') }}
      and cal.date <= w.last_completed_week_end_date
      and l.channel = 'online'

),

jc_welcome_bounces as (

    select distinct upper(emailaddress) as email_upper, 'JC' as brand
    from {{ ref('stg_cdp_raw__jc_bounces') }}
    where sendid in (
        select sendid from {{ ref('stg_cdp_raw__jc_sendjobs') }}
        where emailname in {{ welcome_series_emails('JC') }}
    )

),

fa_welcome_bounces as (

    select distinct upper(emailaddress) as email_upper, 'FA' as brand
    from {{ ref('stg_cdp_raw__fa_bounces') }}
    where sendid in (
        select sendid from {{ ref('stg_cdp_raw__fa_sendjobs') }}
        where emailname in {{ welcome_series_emails('FA') }}
    )

),

welcome_bounces as (

    select * from jc_welcome_bounces
    union
    select * from fa_welcome_bounces

),

bot_flagged_enrollments as (

    select
        s.*,
        iff(wb.email_upper is not null, 'Y', 'N') as welcome_bounce_flag
    from loyalty_signups as s
    left join welcome_bounces as wb
        on wb.email_upper = upper(s.email)
       and wb.brand = s.brand

),

bot_weeks as (

    -- A brand-week is a bot week when the share of non-bounced enrollments is below the threshold.
    select
        brand,
        fiscal_year,
        fiscal_week
    from bot_flagged_enrollments
    group by brand, fiscal_year, fiscal_week
    having count(distinct iff(welcome_bounce_flag = 'N', external_customer_id, null))::float
           / nullif(count(distinct external_customer_id), 0) < {{ var('bot_enrollment_threshold_jc') }}

),

bot_fiscal_weeks as (

    -- Legacy joined bot weeks on fiscal year + week only (not brand); kept, but collapsed to one row
    -- per week so a week that is a bot week for both JC and FA no longer duplicates customers.
    select distinct fiscal_year, fiscal_week from bot_weeks

),

-- Online loyalty enrollments since var('loyalty_snapshot_start_fiscal_year') up to the last completed
-- fiscal week, flagged for bot sign-ups. Built once for dim_customer__jc and fct_transaction__jc
-- (CTEs loyalty_signups / *_welcome_bounces / enrollments / bot_enrollment_week in
-- Adhoc Customer.sql and Adhoc_Transaction.sql).
-- Grain: one row per active online loyalty account (external_customer_id).
enrollments as (

    select
        e.mastercustomerid,
        e.external_customer_id,
        e.loyalty_customer_id,
        e.email,
        e.enrolled_at,
        e.brand,
        e.fiscal_year as enrollment_fiscal_year,
        e.fiscal_week as enrollment_fiscal_week,
        e.welcome_bounce_flag,
        e.welcome_bounce_flag as bot_enrolled_flag,
        bw.fiscal_week is not null as is_bot_week,
        iff(e.brand = 'JC', 1, 0) as is_jcrew,
        iff(e.brand = 'FA', 1, 0) as is_factory
    from bot_flagged_enrollments as e
    left join bot_fiscal_weeks as bw
        on bw.fiscal_year = e.fiscal_year
       and bw.fiscal_week = e.fiscal_week

),

latest_online_enrollment as (

    select *
    from enrollments
    where mastercustomerid is not null
    qualify row_number() over (partition by mastercustomerid order by enrolled_at desc, external_customer_id desc) = 1

),

retail_members as (

    -- FilteredData + MAPBRAND: active non-online loyalty members, latest record per loyalty id.
    select
        l.external_customer_id,
        max(iff(lower(trim(l.brand)) in ('jc', 'jcrew'), 1, 0)) as is_jcrew,
        max(iff(lower(trim(l.brand)) in ('fa', 'factory'), 1, 0)) as is_factory
    from (
        select l.*
        from {{ ref('stg_loyalty_jc__customers') }} as l
        where l.status = 'active'
          and l.channel <> 'online'
          and not exists (select 1 from {{ ref('stg_loyalty_jc__delete') }} as d where d.loyalty_customer_id = l.loyalty_customer_id)
          and not exists (select 1 from {{ ref('stg_loyalty_jc__merge') }} as m where m.victim_loyalty_customer_id = l.loyalty_customer_id)
        qualify max(date(l.record_created_date)) over (partition by l.external_customer_id) = date(l.record_created_date)
    ) as l
    group by l.external_customer_id

)

select
    cs.mastercustomerid,
    case
        -- Labels as in the deployed USP_POPULATE_ADHOC_CUSTOMER (repo copy still says Direct / Retail).
        when e.mastercustomerid is not null then 'Ecomm'
        when rm.external_customer_id is not null then 'Stores'
    end as loyalty_signup_channel,
    case
        when e.mastercustomerid is not null then e.enrolled_at::date
        when rm.external_customer_id is not null then cs.c_loyaltysignupdate::date
    end as loyalty_signup_date,
    -- Sign-up date id is suppressed for bounced (bot) enrollments in bot weeks.
    case
        when e.mastercustomerid is not null
            then iff(e.is_bot_week and e.bot_enrolled_flag = 'Y', null, to_varchar(cs.c_loyaltysignupdate, 'YYYYMMDD'))
        when rm.external_customer_id is not null
            then to_varchar(cs.c_loyaltysignupdate, 'YYYYMMDD')
    end as loyalty_signup_date_id,
    coalesce(e.bot_enrolled_flag, 'N') as bot_enrolled_flag,
    coalesce(e.external_customer_id, rm.external_customer_id) as external_customer_id,
    coalesce(e.is_jcrew, rm.is_jcrew) as is_jcrew,
    coalesce(e.is_factory, rm.is_factory) as is_factory
from customersummary as cs
left join latest_online_enrollment as e
    on e.mastercustomerid = cs.mastercustomerid
left join retail_members as rm
    on e.mastercustomerid is null
   and rm.external_customer_id = cs.c_loyaltyid
-- Enforce one row per master customer (legacy DISTINCT/UNION could emit duplicates).
qualify row_number() over (partition by cs.mastercustomerid order by loyalty_signup_date desc nulls last) = 1
