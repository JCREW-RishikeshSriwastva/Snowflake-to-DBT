{{
    config(
        materialized='view',
        unique_key='source_customer_id',
        tags=['cdp_customer','cdp']
    )
}}
WITH
fa_sfmc_contact AS (
    SELECT * FROM {{ source('src_cdp_raw','fa_contacts_extract') }}
    QUALIFY
        ROW_NUMBER()
            OVER (PARTITION BY contact_id ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST)
        = 1
),

fa_sfmc_contact_customers AS (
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
        'FA SFMC Contact' AS customer_source,
        golden_id,
        fa_optin,
        fa_optin_update_date,
        fa_optout_source,
        fa_signup_source,
        brand,
        fa_womens,
        fa_mens,
        fa_crewcuts,
        fa_preference_update_date,
        fa_frequency,
        fa_frequency_update_date,
        createddate,
        lastmodifieddate,
        gender,
        fa_sign_up_store,
        signup_source,
        international,
        city,
        state,
        postal_code,
        country,
        dateofbirth,
        fa_sms_optin_date,
        fa_sms_opt_out_source,
        fa_sms_optin,
        fa_sms_phone,
        fa_sms_signupsource,
        fa_sms_optout_date
    FROM
        fa_sfmc_contact
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['s.customer_source', 's.customer_id']) }} AS source_customer_id,
    {{ native_customer_field_list_from('s') }},
    s.golden_id,
    s.fa_optin,
    s.fa_optin_update_date,
    s.fa_optout_source,
    s.fa_signup_source,
    s.brand,
    s.fa_womens,
    s.fa_mens,
    s.fa_crewcuts,
    s.fa_preference_update_date,
    s.fa_frequency,
    s.fa_frequency_update_date,
    s.createddate,
    s.lastmodifieddate,
    s.gender,
    s.fa_sign_up_store,
    s.signup_source,
    s.international,
    s.city,
    s.state,
    s.postal_code,
    s.country,
    s.dateofbirth,
    s.fa_sms_optin_date,
    s.fa_sms_opt_out_source,
    s.fa_sms_optin,
    s.fa_sms_phone,
    s.fa_sms_signupsource,
    s.fa_sms_optout_date
FROM fa_sfmc_contact_customers AS s
