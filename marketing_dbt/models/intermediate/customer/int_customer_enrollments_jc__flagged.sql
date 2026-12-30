{{ config(materialized='table', tags=['jc']) }}

with active_loyalty_customers as (

    select l.*
    from {{ ref('stg_loyalty_jc__customers') }} as l
    where l.status = 'active'
      and l.loyalty_customer_id not in (select loyalty_customer_id from {{ ref('stg_loyalty_jc__delete') }} union select victim_loyalty_customer_id from {{ ref('stg_loyalty_jc__merge') }})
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

)

select * from enrollments
