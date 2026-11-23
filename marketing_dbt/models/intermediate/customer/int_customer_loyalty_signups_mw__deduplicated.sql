-- Loyalty sign-up attributes per Madewell master customer (customer_summary / customersummary CTEs of
-- Adhoc_Customer_MW.sql and Adhoc_Transaction_MW.sql). Grain: one row per CDP CUSTOMERSUMMARY master customer.
with customersummary as (

    select * from {{ ref('stg_cdp_mw__customersummary') }}

),

latest_online_enrollment as (

    select *
    from {{ ref('int_loyalty_enrollments_mw__bot_flagged') }}
    where mastercustomerid is not null
    qualify row_number() over (partition by mastercustomerid order by enrolled_at desc, external_customer_id desc) = 1

)

select
    cs.mastercustomerid,
    e.mastercustomerid is not null as is_online_enrollment,
    -- Customer dimension label: online enrollment -> Direct, POS sign-up -> Retail.
    case
        when e.mastercustomerid is not null then 'Direct'
        when cs.c_loyaltysignupchannel = 'POS' then 'Retail'
    end as loyalty_signup_channel,
    -- Transaction fact code: online enrollment -> ECOMM, else the CDP sign-up channel (ECOMM / POS).
    iff(e.mastercustomerid is not null, 'ECOMM', cs.c_loyaltysignupchannel) as loyalty_signup_channel_code,
    -- Sign-up date is suppressed for bounced (bot) enrollments in bot weeks.
    iff(e.mastercustomerid is not null and e.is_bot_week and e.bot_enrolled_flag = 'Y', null, cs.c_loyaltysignupdate) as loyalty_signup_date,
    to_varchar(loyalty_signup_date, 'YYYYMMDD') as loyalty_signup_date_id,
    coalesce(e.bot_enrolled_flag, 'N') as bot_enrolled_flag
from customersummary as cs
left join latest_online_enrollment as e
    on e.mastercustomerid = cs.mastercustomerid
qualify row_number() over (partition by cs.mastercustomerid order by loyalty_signup_date desc nulls last) = 1
