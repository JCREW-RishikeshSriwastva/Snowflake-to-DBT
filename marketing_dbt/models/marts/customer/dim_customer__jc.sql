-- J.Crew / Factory customer dimension (replaces USP_POPULATE_ADHOC_CUSTOMER -> RPT."Adhoc Customer").
-- Grain: one row per CDP_JC master customer (mastercustomerkey from dim_master_customer_key, source = 2).
with demos as (

    select
        mastercustomerid,
        gender,
        dob,
        try_to_number(left(dob, 4)) as birth_year,
        try_to_number(right(dob, 2)) as birth_month,
        try_to_number(hhi) as hhi,
        marital_status
    from {{ ref('stg_data_science__jcfa_tu_demos') }}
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

-- TransUnion demographics per master customer (CTE demographic in Adhoc Customer.sql).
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

-- SFMC (Salesforce contact) J.Crew / Factory email opt-in per CDP_JC master customer (CTE SFMC_OPT_IN, Adhoc Customer.sql).
-- Grain: one row per mastercustomerid.
sfmc_opt_ins as (

    select
        mc.mastercustomerid,
        max(iff(c.jc_optin_c = true and c.jc_optin_update_date_c is not null, 'Yes', 'No')) as sfmc_jc_opt_in,
        max(iff(c.fa_optin_c = true and c.fa_optin_update_date_c is not null, 'Yes', 'No')) as sfmc_fa_opt_in
    from {{ ref('stg_salesforce__contact') }} as c
    inner join {{ ref('stg_cdp_jc__mastercustomer') }} as mc
        on mc.customerid = c.id
    where (c.jc_optin_c = true and c.jc_optin_update_date_c is not null)
       or (c.fa_optin_c = true and c.fa_optin_update_date_c is not null)
    group by mc.mastercustomerid

),

customersummary as (

    select * from {{ ref('stg_cdp_jc__customersummary') }}

),

keys as (

    select * from {{ ref('dim_master_customer_key') }} where source = 2

),

final as (

    select
        'JCFA' as source,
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
        iff(cs.c_loyaltytier in ('Green', 'Navy', 'Gold'), cs.c_loyaltytier, 'Non-Loyalty') as loyalty_tier,
        iff(cs.c_loyaltytier in ('Green', 'Navy', 'Gold'), cs.c_loyaltytier, 'Non-Loyalty') as loyalty_sub_tier,
        cs.c_rewarddollarsavailable as reward_dollars_available,
        to_date(cs.c_lastredemptiondate) as customer_loyalty_last_redemption_date,
        ls.loyalty_signup_date_id as customer_loyalty_signup_date,
        null::varchar as ds_department_affinity_1_mw,
        cs.c_dsdepartmentaffinity1jc as ds_department_affinity_1_jc,
        cs.c_dsdepartmentaffinity1fa as ds_department_affinity_1_fa,
        null::varchar as ds_department_affinity_2_mw,
        cs.c_dsdepartmentaffinity2jc as ds_department_affinity_2_jc,
        cs.c_dsdepartmentaffinity2fa as ds_department_affinity_2_fa,
        null::varchar as ds_department_affinity_3_mw,
        cs.c_dsdepartmentaffinity3jc as ds_department_affinity_3_jc,
        cs.c_dsdepartmentaffinity3fa as ds_department_affinity_3_fa,
        null::varchar as ds_discount_sensitivity_segment_mw,
        cs.c_dsdiscountsensitivitysegmentjc as ds_discount_sensitivity_segment_jc,
        cs.c_dsdiscountsensitivitysegmentfa as ds_discount_sensitivity_segment_fa,
        null::varchar as ds_churn_segment_mw,
        cs.c_dschurnsegmentjc as ds_churn_segment_jc,
        cs.c_dschurnsegmentfa as ds_churn_segment_fa,
        null::varchar as ds_class_affinity_1,
        null::varchar as ds_class_affinity_2,
        null::varchar as ds_class_affinity_3,
        cs.c_plccflag = 'Y' and (cs.c_plccclosedate is null or date(cs.c_plccclosedate) in ('9999-01-01', '1900-01-01')) as is_current_plcc,
        cs.c_cobrandflag = 'Y' and (cs.c_cobrandclosedate is null or date(cs.c_cobrandclosedate) in ('9999-01-01')) as is_current_cobrand,
        iff(is_current_plcc or is_current_cobrand, 'JCCC Cardholders', 'Non-JCCC Cardholders') as current_jccc_creditcardholder,
        iff(is_current_plcc, 'Yes', 'No') as current_plcc_creditcardholder,
        iff(is_current_cobrand, 'Yes', 'No') as current_cobrand_creditcardholder,
        case
            when is_current_plcc and is_current_cobrand then 'PLCC & Co-brand'
            when is_current_plcc then 'PLCC'
            when is_current_cobrand then 'Co-brand'
            else 'None'
        end as current_jccc_cardholder_type,
        cs.c_plccflag as plcc_flag,
        cs.c_cobrandflag as cobrand_flag,
        to_date(cs.c_plccsignupdate) as plcc_sign_up_date,
        to_date(cs.c_plccclosedate) as plcc_close_date,
        to_date(cs.c_cobrandsignupdate) as cobrand_sign_up_date,
        to_date(cs.c_cobrandclosedate) as cobrand_close_date,
        null::varchar as sfmc_mw_opt_in,
        iff(s.sfmc_jc_opt_in = 'Yes', 'Yes', 'No') as sfmc_jc_opt_in,
        iff(s.sfmc_fa_opt_in = 'Yes', 'Yes', 'No') as sfmc_fa_opt_in,
        iff((cs.donotemail <> 'Y' or cs.donotemail is null) and cs.emailstatus in ('U', 'V')
            and (cs.c_donotemailjc <> 'Y' or cs.c_donotemailjc is null), 'Y', 'N') as jc_emailable,
        iff((cs.donotemail <> 'Y' or cs.donotemail is null) and cs.emailstatus in ('U', 'V')
            and (cs.c_donotemailfa <> 'Y' or cs.c_donotemailfa is null), 'Y', 'N') as fa_emailable,
        null::varchar as close_store,
        null::varchar as distance_to_closest_store,
        null::varchar as primary_store,
        null::varchar as do_not_mail,
        iff(s.sfmc_jc_opt_in = 'Yes', 1, 2) as sfmc_jc_opt_in_sort,
        iff(s.sfmc_fa_opt_in = 'Yes', 1, 2) as sfmc_fa_opt_in_sort,
        null::number as sfmc_mw_opt_in_sort,
        case
            when is_current_plcc and is_current_cobrand then 3
            when is_current_plcc then 1
            when is_current_cobrand then 2
            else 4
        end as current_jccc_cardholder_type_sort,
        iff(jc_emailable = 'Y', 1, 2) as jc_emailable_sort,
        iff(fa_emailable = 'Y', 1, 2) as fa_emailable_sort,
        iff(suspect_flag = 'Yes', 1, 2) as suspect_flag_sort,
        case when ls.is_jcrew = 1 then 'J.Crew' when ls.is_factory = 1 then 'Factory' end as enrollment_brand,
        case when ls.is_jcrew = 1 then 1 when ls.is_factory = 1 then 2 end as enrollment_brand_sort,
        md5(
            coalesce(to_char(cs.closeststore), '') || '|' || coalesce(to_char(cs.c_closeststorefa), '') || '|'
            || coalesce(to_char(cs.c_closeststorejc), '') || '|' || coalesce(to_char(cs.closeststoredistancegroup), '') || '|'
            || coalesce(to_char(cs.c_distancetocloseststorefa), '') || '|' || coalesce(to_char(cs.c_distancetocloseststorejc), '') || '|'
            || coalesce(to_char(cs.primarystore), '') || '|' || coalesce(to_char(cs.c_primaryphysicalstorejc), '') || '|'
            || coalesce(to_char(cs.c_primaryphysicalstorefa), '') || '|' || coalesce(to_char(cs.primaryorganization), '')
        ) as store_hash_key
    from customersummary as cs
    inner join keys as k
        on k.mastercustomerid = cs.mastercustomerid
    left join {{ ref('int_customer_loyalty_signups_jc__deduplicated') }} as ls
        on ls.mastercustomerid = cs.mastercustomerid
    left join sfmc_opt_ins as s
        on s.mastercustomerid = cs.mastercustomerid
    left join demographics as dg
        on dg.mastercustomerid = cs.mastercustomerid

)

select * exclude (is_current_plcc, is_current_cobrand)
from final
-- NOTE legacy difference: one row per master customer is enforced (design D23); legacy SELECT DISTINCT kept
-- duplicates when sign-up / demographic rows differed.
qualify row_number() over (partition by mastercustomerid order by mastercustomerkey) = 1
