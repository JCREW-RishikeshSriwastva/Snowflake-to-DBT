-- Madewell customer dimension (replaces USP_POPULATE_ADHOC_CUSTOMER_MW -> RPT."Adhoc_Customer_MW").
-- Same column contract as dim_customer__jc (JCFA-only columns NULL). Grain: one row per CDP master customer.
-- The legacy AGG_AND_BRAND CTE (portfolio / primary spend / omni flags) was never selected and is not rebuilt (design D24).
with demos as (

    select
        mastercustomerid,
        gender,
        dob,
        try_to_number(left(dob, 4)) as birth_year,
        try_to_number(right(dob, 2)) as birth_month,
        try_to_number(hhi) as hhi,
        marital_status
    from {{ ref('stg_data_science__mw_tu_demos') }}
    where mastercustomerid is not null

),

labelled as (

    select
        mastercustomerid,
        case gender when 'M' then 'Male' when 'F' then 'Female' else 'Missing' end as gender,
        case
            when month(current_date()) < birth_month then year(current_date()) - birth_year - 1
            else year(current_date()) - birth_year
        end as age,
        birth_year,
        case
            when birth_year <= 1964 then 'Boomers'
            when birth_year between 1965 and 1980 then 'Gen X'
            when birth_year between 1981 and 1996 then 'Millennials'
            when birth_year between 1997 and 2011 then 'Gen Z'
            when birth_year >= 2012 and birth_year <= year(current_date()) then 'Gen Alpha'
            else 'Missing'
        end as age_generation,
        hhi,
        case
            when hhi < 100000 then '< $100K'
            when hhi >= 100000 and hhi < 250000 then '$100K–$249K'
            when hhi >= 250000 then '$250K+'
            else 'Missing'
        end as hhi_bucket,
        case
            when hhi < 100000 then 1
            when hhi >= 100000 and hhi < 250000 then 2
            when hhi >= 250000 then 3
            else 4
        end as hhi_bucket_sort,
        case marital_status
            when 'W' then 'Widowed' when 'M' then 'Married' when 'S' then 'Single' when 'D' then 'Divorced'
            else 'Missing'
        end as marital_status,
        (iff(gender in ('M', 'F'), 1, 0) + iff(birth_year is not null, 1, 0)
            + iff(hhi is not null, 1, 0) + iff(marital_status in ('W', 'M', 'S', 'D'), 1, 0)) as populated_attribute_count
    from demos

),

-- TransUnion demographics per master customer (CTE demographic in Adhoc_Customer_MW.sql).
-- Grain: one row per mastercustomerid (row with most populated attributes wins; legacy DISTINCT could duplicate).
demographics as (

    select
        mastercustomerid,
        gender,
        age,
        birth_year,
        age_generation,
        hhi,
        hhi_bucket,
        hhi_bucket_sort,
        marital_status,
        case gender when 'Female' then 1 when 'Male' then 2 when 'Missing' then 3 end as gender_sort,
        case age_generation
            when 'Gen Alpha' then 1 when 'Gen Z' then 2 when 'Millennials' then 3
            when 'Gen X' then 4 when 'Boomers' then 5 when 'Missing' then 6
        end as age_generation_sort
    from labelled
    qualify row_number() over (partition by mastercustomerid order by populated_attribute_count desc, birth_year desc nulls last) = 1

),

-- SFMC (Salesforce contact) Madewell email opt-in per CDP master customer (CTE SFMC_OPT_IN, Adhoc_Customer_MW.sql).
-- Grain: one row per mastercustomerid.
sfmc_opt_ins as (

    select
        mc.mastercustomerid,
        'Yes' as sfmc_mw_opt_in
    from {{ ref('stg_salesforce__contact') }} as c
    inner join {{ ref('stg_cdp_mw__mastercustomer') }} as mc
        on mc.customerid = c.id
    where c.mw_optin_c = true
      and c.mw_optin_update_date_c is not null
    group by mc.mastercustomerid

),

customersummary as (

    select * from {{ ref('stg_cdp_mw__customersummary') }}

),

keys as (

    select * from {{ ref('dim_master_customer_key') }} where source = 1

),

final as (

    select
        'MW' as source,
        cs.mastercustomerid,
        k.customer_id as mastercustomerkey,
        dg.gender,
        dg.age,
        dg.birth_year,
        dg.age_generation,
        dg.hhi,
        dg.marital_status,
        dg.gender_sort,
        dg.age_generation_sort,
        dg.hhi_bucket,
        dg.hhi_bucket_sort,
        iff(dg.mastercustomerid is not null, 'Yes', 'No') as demographic_flag,
        iff(cs.c_employeeflag = 'Y', 'Yes', 'No') as employee_flag,
        iff(cs.c_employeeflag = 'Y' and to_date(cs.c_employeeenddate) is null, 'Included', 'Excluded') as current_employee,
        iff(cs.c_suspectflag = 'Y', 'Yes', 'No') as suspect_flag,
        cs.buyeridentification as buyer_identification,
        iff(cs.c_loyaltyflag = 'Y', 'Loyalty', 'Non-Loyalty') as loyalty_flag,
        ls.loyalty_signup_channel,
        case
            when lower(cs.c_loyaltytier) like '%insider%' then 'Insider'
            when lower(cs.c_loyaltytier) like '%star%' then 'Star'
            when lower(cs.c_loyaltytier) like '%icon+%' then 'Icon+'
            when lower(cs.c_loyaltytier) like '%icon%' then 'Icon'
            else 'Non-Loyalty'
        end as loyalty_tier,
        case
            when lower(cs.c_loyaltytier) like '%insider%' then 'Insider'
            when lower(cs.c_loyaltytier) like '%star%' then 'Star'
            when lower(cs.c_loyaltytier) like '%icon%' then 'Icon'
            else 'Non-Loyalty'
        end as loyalty_sub_tier,
        cs.c_rewarddollarsavailable as reward_dollars_available,
        to_date(cs.c_lastredemptiondate) as customer_loyalty_last_redemption_date,
        ls.loyalty_signup_date_id as customer_loyalty_signup_date,
        cs.c_dsdepartmentaffinity1 as ds_department_affinity_1_mw,
        null::varchar as ds_department_affinity_1_jc,
        null::varchar as ds_department_affinity_1_fa,
        cs.c_dsdepartmentaffinity2 as ds_department_affinity_2_mw,
        null::varchar as ds_department_affinity_2_jc,
        null::varchar as ds_department_affinity_2_fa,
        cs.c_dsdepartmentaffinity3 as ds_department_affinity_3_mw,
        null::varchar as ds_department_affinity_3_jc,
        null::varchar as ds_department_affinity_3_fa,
        cs.c_dsdiscountsensitivitysegment as ds_discount_sensitivity_segment_mw,
        null::varchar as ds_discount_sensitivity_segment_jc,
        null::varchar as ds_discount_sensitivity_segment_fa,
        cs.c_dschurnsegment as ds_churn_segment_mw,
        null::varchar as ds_churn_segment_jc,
        null::varchar as ds_churn_segment_fa,
        cs.c_dsclassaffinity1 as ds_class_affinity_1,
        cs.c_dsclassaffinity2 as ds_class_affinity_2,
        cs.c_dsclassaffinity3 as ds_class_affinity_3,
        null::varchar as current_jccc_creditcardholder,
        null::varchar as current_plcc_creditcardholder,
        null::varchar as current_cobrand_creditcardholder,
        null::varchar as current_jccc_cardholder_type,
        null::varchar as plcc_flag,
        null::varchar as cobrand_flag,
        null::date as plcc_sign_up_date,
        null::date as plcc_close_date,
        null::date as cobrand_sign_up_date,
        null::date as cobrand_close_date,
        iff(s.sfmc_mw_opt_in = 'Yes', 'Yes', 'No') as sfmc_mw_opt_in,
        null::varchar as sfmc_jc_opt_in,
        null::varchar as sfmc_fa_opt_in,
        null::varchar as jc_emailable,
        null::varchar as fa_emailable,
        cs.closeststore as close_store,
        cs.closeststoredistancegroup as distance_to_closest_store,
        cs.primarystore as primary_store,
        cs.donotmail as do_not_mail,
        null::number as sfmc_jc_opt_in_sort,
        null::number as sfmc_fa_opt_in_sort,
        iff(s.sfmc_mw_opt_in = 'Yes', 1, 2) as sfmc_mw_opt_in_sort,
        null::number as current_jccc_cardholder_type_sort,
        null::number as jc_emailable_sort,
        null::number as fa_emailable_sort,
        iff(suspect_flag = 'Yes', 1, 2) as suspect_flag_sort,
        case when ls.loyalty_signup_date_id is not null then 'Madewell' end as enrollment_brand,
        case when ls.loyalty_signup_date_id is not null then 3 end as enrollment_brand_sort,
        md5(
            'MW' || '|' || coalesce(to_char(cs.closeststore), '') || '|'
            || coalesce(to_char(cs.closeststoredistancegroup), '') || '|' || coalesce(to_char(cs.primarystore), '')
        ) as store_hash_key
    from customersummary as cs
    inner join keys as k
        on k.mastercustomerid = cs.mastercustomerid
    left join {{ ref('int_customer_loyalty_signups_mw__deduplicated') }} as ls
        on ls.mastercustomerid = cs.mastercustomerid
    left join demographics as dg
        on dg.mastercustomerid = cs.mastercustomerid
    left join sfmc_opt_ins as s
        on s.mastercustomerid = cs.mastercustomerid

)

select *
from final
-- NOTE legacy difference: one row per master customer is enforced (design D23).
qualify row_number() over (partition by mastercustomerid order by mastercustomerkey) = 1
