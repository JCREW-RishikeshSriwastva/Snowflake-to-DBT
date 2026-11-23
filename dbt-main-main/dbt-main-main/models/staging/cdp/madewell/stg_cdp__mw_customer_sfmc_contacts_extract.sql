{{
    config(
        materialized='view',
        unique_key='source_customer_id',
        tags=['transunion','cdp','cdp_customer']
    )
}}
WITH
mw_sfmc_contact AS (
    SELECT * FROM {{ source('src_cdp_raw','mw_contacts_extract') }}
    QUALIFY
        ROW_NUMBER()
            OVER (PARTITION BY contact_id ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST)
        = 1
),

mw_sfmc_contact_customers AS (
    SELECT
        contact_id AS customer_id,
        loyalty_id,
        NULL AS uuid,
        first_name,
        NULL AS middle_name,
        last_name,
        email_address AS email,
        mobile_phone AS primary_phone,
        mobile_phone AS secondary_phone,
        mobile_phone AS mobile_phone,
        NULL AS birth_month,
        NULL AS birth_day,
        NULL AS do_not_mail,
        NULL AS always_mail,
        NULL AS do_not_rent,
        NULL AS ds_churn_segment,
        NULL AS ds_clv_revenue_one_year,
        NULL AS clv_profit_one_year,
        NULL AS ds_discount_sensitivity_segment,
        NULL AS ds_department_affinity_1,
        NULL AS ds_department_affinity_2,
        NULL AS ds_department_affinity_3,
        NULL AS ds_class_affinity_1,
        NULL AS ds_class_affinity_2,
        NULL AS ds_class_affinity_3,
        NULL AS ds_head_room,
        NULL AS ds_persona,
        NULL AS ds_flex_1,
        NULL AS ds_flex_2,
        NULL AS ds_flex_3,
        NULL AS ds_flex_4,
        NULL AS ds_flex_5,
        ingested_datetime AS last_updated_datetime,
        'MW SFMC Contact' AS customer_source,
        golden_id,
        mw_optin,
        mw_optin_update_date,
        mw_optout_source,
        mw_signup_source,
        brand,
        mw_womens,
        mw_mens,
        mw_both,
        mw_preference_update_date,
        mw_frequency,
        mw_frequency_update_date,
        createddate,
        lastmodifieddate,
        gender,
        mw_sign_up_store,
        signup_source,
        international,
        city,
        state,
        postal_code,
        country,
        dateofbirth,
        mw_sms_optin_date,
        mw_sms_opt_out_source,
        mw_sms_optin,
        mw_sms_phone,
        mw_sms_signupsource,
        mw_sms_optout_date
    FROM
        mw_sfmc_contact
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['s.customer_source', 's.customer_id']) }} AS source_customer_id,
    {{ native_customer_field_list_from('s') }},
    s.golden_id,
    s.mw_optin,
    s.mw_optin_update_date,
    s.mw_optout_source,
    s.mw_signup_source,
    s.brand,
    s.mw_womens,
    s.mw_mens,
    s.mw_both,
    s.mw_preference_update_date,
    s.mw_frequency,
    s.mw_frequency_update_date,
    s.createddate,
    s.lastmodifieddate,
    s.gender,
    s.mw_sign_up_store,
    s.signup_source,
    s.international,
    s.city,
    s.state,
    s.postal_code,
    s.country,
    s.dateofbirth,
    s.mw_sms_optin_date,
    s.mw_sms_opt_out_source,
    s.mw_sms_optin,
    s.mw_sms_phone,
    s.mw_sms_signupsource,
    s.mw_sms_optout_date
FROM mw_sfmc_contact_customers AS s
