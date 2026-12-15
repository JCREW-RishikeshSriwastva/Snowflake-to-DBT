{{ config(materialized='ephemeral') }}

-- Madewell customer dimension (replaces USP_POPULATE_ADHOC_CUSTOMER_MW -> RPT."Adhoc_Customer_MW").
-- Same column contract as dim_customer__jc (JCFA-only columns NULL). Grain: one row per CDP master customer.
-- The legacy AGG_AND_BRAND CTE (portfolio / primary spend / omni flags) was never selected and is not rebuilt (design D24).
-- TransUnion demographics per master customer (CTE demographic in Adhoc_Customer_MW.sql). Same SELECT DISTINCT as the SP.
with demographic as (

    select distinct
        mastercustomerid,
        case gender
            when 'M' then 'Male'
            when 'F' then 'Female'
            else 'Missing' end as "Gender",
        case
            when month(current_date()) < right(dob, 2)::numeric
                then year(current_date()) - left(dob, 4)::numeric - 1
            else year(current_date()) - left(dob, 4)::numeric
        end as age,
        left(dob, 4)::numeric as birth_year,
        case
            when birth_year <= 1964 then 'Boomers'
            when birth_year >= 1965 and birth_year <= 1980 then 'Gen X'
            when birth_year >= 1981 and birth_year <= 1996 then 'Millennials'
            when birth_year >= 1997 and birth_year <= 2011 then 'Gen Z'
            when birth_year >= 2012 and birth_year <= year(current_date()) then 'Gen Alpha'
            else 'Missing'
        end as age_generation,
        hhi as hhi,
        case
            when hhi < 100000 then '< $100K'
            when hhi >= 100000 and hhi < 250000 then '$100K' || chr(8211) || '$249K'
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
            when 'W' then 'Widowed'
            when 'M' then 'Married'
            when 'S' then 'Single'
            when 'D' then 'Divorced'
            else 'Missing' end as marital_status,
        case "Gender" when 'Female' then 1 when 'Male' then 2 when 'Missing' then 3 end as gender_sort,
        case age_generation
            when 'Gen Alpha' then 1
            when 'Gen Z' then 2
            when 'Millennials' then 3
            when 'Gen X' then 4
            when 'Boomers' then 5
            when 'Missing' then 6
        end as age_generation_sort
    from {{ ref('stg_data_science__mw_tu_demos') }}

),
-- SFMC (Salesforce contact) Madewell email opt-in per CDP master customer (CTE SFMC_OPT_IN, Adhoc_Customer_MW.sql).
-- Grain: one row per mastercustomerid.
sfmc_opt_ins as (

    select distinct
        mc.mastercustomerid,
        'Yes' as sfmc_mw_opt_in
    from {{ ref('stg_salesforce__contact') }} as c
    left join {{ ref('stg_cdp_mw__mastercustomer') }} as mc
        on mc.customerid = c.id
    where c.mw_optin_c = 'TRUE'
      and c.mw_optin_update_date_c is not null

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
        dg."Gender" as gender,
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
        null as sfmc_jc_opt_in_sort,
        null as sfmc_fa_opt_in_sort,
        iff(s.sfmc_mw_opt_in = 'Yes', 1, 2) as sfmc_mw_opt_in_sort,
        null as current_jccc_cardholder_type_sort,
        null as jc_emailable_sort,
        null as fa_emailable_sort,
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
    left join demographic as dg
        on dg.mastercustomerid = cs.mastercustomerid
    left join sfmc_opt_ins as s
        on s.mastercustomerid = cs.mastercustomerid

)

select distinct *
from final
-- Legacy match: SELECT DISTINCT, as in the procedure (no extra one-row-per-customer rule).
