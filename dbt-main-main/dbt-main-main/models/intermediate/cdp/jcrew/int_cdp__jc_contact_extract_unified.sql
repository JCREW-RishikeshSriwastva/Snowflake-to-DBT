{{
    config(
        materialized='table',
        unique_key='contact_id',
        tags=['cdp_customer','cdp']
    )
}}

{#-
  JC + FA contact extract shaping is inlined from the staging models (no ref to stg_*).
  Reads only source(): src_cdp_raw.jc_contacts_extract and src_cdp_raw.fa_contacts_extract.
  rowcreated is the MIN(ingested_datetime) per contact_id across both raw sources so the
  earliest-seen timestamp is preserved alongside the latest record. bm_cust_nbr is not provided
  by SFMC contacts, so it is emitted as NULL to keep the schema aligned with the unified source.
-#}

WITH
min_ingested AS (
    SELECT contact_id, MIN(ingested_datetime) AS rowcreated
    FROM (
        SELECT contact_id, ingested_datetime
        FROM {{ source('src_cdp_raw','jc_contacts_extract') }}
        UNION ALL
        SELECT contact_id, ingested_datetime
        FROM {{ source('src_cdp_raw','fa_contacts_extract') }}
    )
    GROUP BY contact_id
),

jc_sfmc_contact AS (
    SELECT * FROM {{ source('src_cdp_raw','jc_contacts_extract') }}
    QUALIFY
        ROW_NUMBER()
            OVER (PARTITION BY contact_id ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST)
        = 1
),

jc_sfmc_contact_customers AS (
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
        'JC SFMC Contact' AS customer_source,
        golden_id,
        jc_optin,
        jc_optin_update_date,
        jc_optout_source,
        jc_signup_source,
        brand,
        jc_womens,
        jc_men,
        jc_crewcuts,
        jc_preference_update_date,
        jc_frequency,
        jc_frequency_update_date,
        createddate,
        lastmodifieddate,
        gender,
        jc_sign_up_store,
        signup_source,
        international,
        city,
        state,
        postal_code,
        country,
        dateofbirth,
        jc_sms_optin_date,
        jc_sms_optout_source,
        jc_sms_optin,
        jc_sms_phone,
        jc_sms_signupsource,
        jc_sms_optout_date
    FROM
        jc_sfmc_contact
),

jc AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['s.customer_source', 's.customer_id']) }} AS source_customer_id,
        {{ native_customer_field_list_from('s') }},
        s.golden_id,
        s.jc_optin,
        s.jc_optin_update_date,
        s.jc_optout_source,
        s.jc_signup_source,
        s.brand,
        s.jc_womens,
        s.jc_men,
        s.jc_crewcuts,
        s.jc_preference_update_date,
        s.jc_frequency,
        s.jc_frequency_update_date,
        s.createddate,
        s.lastmodifieddate,
        s.gender,
        s.jc_sign_up_store,
        s.signup_source,
        s.international,
        s.city,
        s.state,
        s.postal_code,
        s.country,
        s.dateofbirth,
        s.jc_sms_optin_date,
        s.jc_sms_optout_source,
        s.jc_sms_optin,
        s.jc_sms_phone,
        s.jc_sms_signupsource,
        s.jc_sms_optout_date
    FROM jc_sfmc_contact_customers AS s
),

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
),

fa AS (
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
)

SELECT
    coalesce(jc.customer_id, fa.customer_id) AS contact_id,
    jc.source_customer_id AS jc_source_customer_id,
    fa.source_customer_id AS fa_source_customer_id,

    coalesce(jc.customer_source, fa.customer_source) AS customer_source,
    coalesce(jc.loyalty_id, fa.loyalty_id) AS loyalty_id,
    coalesce(jc.uuid, fa.uuid) AS uuid,
    coalesce(jc.first_name, fa.first_name) AS first_name,
    coalesce(jc.middle_name, fa.middle_name) AS middle_name,
    coalesce(jc.last_name, fa.last_name) AS last_name,
    coalesce(jc.email, fa.email) AS email,
    coalesce(jc.primary_phone, fa.primary_phone) AS primary_phone,
    coalesce(jc.secondary_phone, fa.secondary_phone) AS secondary_phone,
    coalesce(jc.mobile_phone, fa.mobile_phone) AS mobile_phone,
    coalesce(jc.birth_month, fa.birth_month) AS birth_month,
    coalesce(jc.birth_day, fa.birth_day) AS birth_day,
    coalesce(jc.do_not_mail, fa.do_not_mail) AS do_not_mail,
    coalesce(jc.always_mail, fa.always_mail) AS always_mail,
    coalesce(jc.do_not_rent, fa.do_not_rent) AS do_not_rent,
    coalesce(jc.ds_churn_segment, fa.ds_churn_segment) AS ds_churn_segment,
    coalesce(jc.ds_clv_revenue_one_year, fa.ds_clv_revenue_one_year) AS ds_clv_revenue_one_year,
    coalesce(jc.clv_profit_one_year, fa.clv_profit_one_year) AS clv_profit_one_year,
    coalesce(jc.ds_discount_sensitivity_segment, fa.ds_discount_sensitivity_segment) AS ds_discount_sensitivity_segment,
    coalesce(jc.ds_department_affinity_1, fa.ds_department_affinity_1) AS ds_department_affinity_1,
    coalesce(jc.ds_department_affinity_2, fa.ds_department_affinity_2) AS ds_department_affinity_2,
    coalesce(jc.ds_department_affinity_3, fa.ds_department_affinity_3) AS ds_department_affinity_3,
    coalesce(jc.ds_class_affinity_1, fa.ds_class_affinity_1) AS ds_class_affinity_1,
    coalesce(jc.ds_class_affinity_2, fa.ds_class_affinity_2) AS ds_class_affinity_2,
    coalesce(jc.ds_class_affinity_3, fa.ds_class_affinity_3) AS ds_class_affinity_3,
    coalesce(jc.ds_head_room, fa.ds_head_room) AS ds_head_room,
    coalesce(jc.ds_persona, fa.ds_persona) AS ds_persona,
    coalesce(jc.ds_flex_1, fa.ds_flex_1) AS ds_flex_1,
    coalesce(jc.ds_flex_2, fa.ds_flex_2) AS ds_flex_2,
    coalesce(jc.ds_flex_3, fa.ds_flex_3) AS ds_flex_3,
    coalesce(jc.ds_flex_4, fa.ds_flex_4) AS ds_flex_4,
    coalesce(jc.ds_flex_5, fa.ds_flex_5) AS ds_flex_5,
    coalesce(jc.last_updated_datetime, fa.last_updated_datetime) AS last_updated_datetime,
    coalesce(jc.golden_id, fa.golden_id) AS golden_id,

    jc.jc_optin AS jc_optin,
    fa.fa_optin AS fa_optin,
    jc.jc_optin_update_date AS jc_optin_update_date,
    fa.fa_optin_update_date AS fa_optin_update_date,
    jc.jc_optout_source AS jc_optout_source,
    fa.fa_optout_source AS fa_optout_source,
    jc.jc_signup_source AS jc_signup_source,
    fa.fa_signup_source AS fa_signup_source,
    jc.brand AS jc_brand,
    fa.brand AS fa_brand,
    jc.jc_womens AS jc_womens,
    fa.fa_womens AS fa_womens,
    jc.jc_men AS jc_men,
    fa.fa_mens AS fa_mens,
    jc.jc_crewcuts AS jc_crewcuts,
    fa.fa_crewcuts AS fa_crewcuts,
    jc.jc_preference_update_date AS jc_preference_update_date,
    fa.fa_preference_update_date AS fa_preference_update_date,
    jc.jc_frequency AS jc_frequency,
    fa.fa_frequency AS fa_frequency,
    jc.jc_frequency_update_date AS jc_frequency_update_date,
    fa.fa_frequency_update_date AS fa_frequency_update_date,
    coalesce(jc.createddate, fa.createddate) AS createddate,
    coalesce(jc.lastmodifieddate, fa.lastmodifieddate) AS lastmodifieddate,
    coalesce(jc.gender, fa.gender) AS gender,
    jc.jc_sign_up_store AS jc_sign_up_store,
    fa.fa_sign_up_store AS fa_sign_up_store,
    jc.signup_source AS signup_source_jc,
    fa.signup_source AS signup_source_fa,
    coalesce(jc.international, fa.international) AS international,
    coalesce(jc.city, fa.city) AS city,
    coalesce(jc.state, fa.state) AS state,
    coalesce(jc.postal_code, fa.postal_code) AS postal_code,
    coalesce(jc.country, fa.country) AS country,
    coalesce(jc.dateofbirth, fa.dateofbirth) AS dateofbirth,

    jc.jc_sms_optin_date AS jc_sms_optin_date,
    fa.fa_sms_optin_date AS fa_sms_optin_date,
    jc.jc_sms_optout_source AS jc_sms_optout_source,
    fa.fa_sms_opt_out_source AS fa_sms_opt_out_source,
    jc.jc_sms_optin AS jc_sms_optin,
    fa.fa_sms_optin AS fa_sms_optin,
    jc.jc_sms_phone AS jc_sms_phone,
    fa.fa_sms_phone AS fa_sms_phone,
    jc.jc_sms_signupsource AS jc_sms_signupsource,
    fa.fa_sms_signupsource AS fa_sms_signupsource,
    jc.jc_sms_optout_date AS jc_sms_optout_date,
    fa.fa_sms_optout_date AS fa_sms_optout_date,

    CAST(NULL AS VARCHAR) AS bm_cust_nbr,
    mi.rowcreated
FROM jc
FULL OUTER JOIN fa ON jc.customer_id = fa.customer_id
LEFT JOIN min_ingested AS mi
    ON mi.contact_id = COALESCE(jc.customer_id, fa.customer_id)
