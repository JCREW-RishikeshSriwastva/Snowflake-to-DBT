-- Loyalty sign-up attributes per J.Crew/Factory master customer (customer_summary / CUSTOMERSUMMARY CTEs of
-- Adhoc Customer.sql and Adhoc_Transaction.sql): online enrollment (Direct, bot-filtered sign-up date) else
-- active retail loyalty member (Retail). Grain: one row per CDP_JC CUSTOMERSUMMARY master customer.
with customersummary as (

    select * from {{ ref('stg_cdp_jc__customersummary') }}

),

enrollments as (
    select * from {{ ref('int_customer_enrollments_jc__flagged') }}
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
        max(iff(lower(trim({{ jcfa_loyalty_brand('l.brand') }})) in ('jc', 'jcrew'), 1, 0)) as is_jcrew,
        max(iff(lower(trim({{ jcfa_loyalty_brand('l.brand') }})) in ('fa', 'factory'), 1, 0)) as is_factory
    from (
        select l.*
        from {{ ref('stg_loyalty_jc__customers') }} as l
        where l.status = 'active'
          and l.channel <> 'online'
          and l.loyalty_customer_id not in (select loyalty_customer_id from {{ ref('stg_loyalty_jc__delete') }} union select victim_loyalty_customer_id from {{ ref('stg_loyalty_jc__merge') }})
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
