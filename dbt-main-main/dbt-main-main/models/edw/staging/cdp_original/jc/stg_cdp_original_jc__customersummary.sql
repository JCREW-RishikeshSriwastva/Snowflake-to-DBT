WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('cdp_original_jc', 'customersummary'), quote_identifiers=false) }}
    FROM {{ source('cdp_original_jc', 'customersummary') }}
),

renamed AS (
    SELECT
        mastercustomerid as master_customer_id, --PII
        primarybrand as primary_brand_name,
        primaryorganization as primary_organization,
        country as customer_country,
        state as state,
        city as city,
        zipcode as zip_code,
        gender as gender,
        aovgroup as aov_group,
        age as age,
        birthmonth as birth_month,
        birthyear as birth_year,
        customerstatus as customer_status,
        birthdate as birth_date,
        c_loyaltyid as loyalty_id,
        c_loyaltyflag as loyalty_flag,
        to_date(c_loyaltysignupdate) as loyalty_signup_date,
        c_loyaltytier as loyalty_tier,
        c_expiredpoints as expired_points,
        c_loyaltysignupstore as loyalty_signup_store,
        c_loyaltysignupchannel as loyalty_signup_channel,
        to_date(c_plccsignupdate) as plcc_signup_date,
        c_plccsignupstore as plcc_signup_store,
        c_plccsignupchannel as plcc_signup_channel,
        c_plccstatus as plcc_status,
        c_plccflag as plcc_flag,
        c_employeeflag as employee_flag,
        c_crossbrandflag as cross_brand_flag,
        frequencygroup as frequency_group,
        to_date(c_cobrandsignupdate) as cobrand_signup_date,
        to_date(c_cobrandclosedate) as cobrand_close_date,
        c_cobrandsignupstore as cobrand_signup_store,
        c_cobrandsignupchannel as cobrand_signup_channel,
        c_cobrandapplicationstatus as cobrand_application_status,
        c_cobrandstatus as cobrand_status,
        c_cobrandflag as cobrand_flag,
        c_plccpartnerid as plcc_partner_id,
        c_cobrandpartnerid as cobrand_partner_id,

        -- follow section include JC only fields
        to_date(firsttransactiondate) AS first_transaction_date,
        to_date(lasttransactiondate) AS last_transaction_date,
        to_date(c_firsttransactiondatejc) as first_transaction_date_jc,
        to_date(c_lasttransactiondatejc) as last_transaction_date_jc,
        c_closeststorejc as closest_store_id_jc,
        c_distancetocloseststorejc as distance_to_closest_store_jc,
        c_primaryphysicalstorejc as primary_store_id_jc,
        c_distancetoprimaryphysicalstorejc as distance_to_primary_store_jc,
        c_plccapplicationstatus as plcc_application_status,
        to_date(c_plccclosedate) as plcc_close_date,
        c_futurehighvaluetierjc as future_high_value_tier_jc,
        c_highvaluetierjc as high_value_tier_jc,
        c_lifecyclestatusjc as life_cycle_status_jc,
        c_mostcommonchanneljc as most_common_channel_jc,
        c_dsdiscountsensitivitysegmentjc as ds_discount_sensitivity_segment_jc,
        c_dsdepartmentaffinity1jc as ds_department_affinity_1_jc,
        c_dsdepartmentaffinity2jc as ds_department_affinity_2_jc,
        c_dsdepartmentaffinity3jc as ds_department_affinity_3_jc,

        -- follow section include FA only fields

        c_closeststorefa as closest_store_id_fa,
        c_distancetocloseststorefa as distance_to_closest_store_fa,
        c_primaryphysicalstorefa as primary_store_id_fa,
        c_distancetoprimaryphysicalstorefa as distance_to_primary_store_fa,
        c_futurehighvaluetierfa as future_high_value_tier_fa,
        c_highvaluetierfa as high_value_tier_fa,
        c_lifecyclestatusfa as life_cycle_status_fa,
        c_mostcommonchannelfa as most_common_channel_fa,
        c_dsdiscountsensitivitysegmentfa as ds_discount_sensitivity_segment_fa,
        c_dsdepartmentaffinity1fa as ds_department_affinity_1_fa,
        c_dsdepartmentaffinity2fa as ds_department_affinity_2_fa,
        c_dsdepartmentaffinity3fa as ds_department_affinity_3_fa,
        to_date(c_firsttransactiondatefa) as first_transaction_date_fa,
        to_date(c_lasttransactiondatefa) as last_transaction_date_fa,

        -- Following section includes PII

        email as email,
        firstname as first_name,
        middlename as middle_name,
        lastname as last_name,
        primaryphone as primary_phone,
        secondaryphone as secondary_phone,
        mobilephone as mobile_phone,
        address1 as address_1,
        address2 as address_2
    FROM source
)

SELECT
    *
FROM renamed