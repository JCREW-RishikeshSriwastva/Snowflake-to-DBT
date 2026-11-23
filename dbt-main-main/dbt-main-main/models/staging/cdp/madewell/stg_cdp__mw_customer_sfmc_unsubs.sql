{{
    config(
        materialized='view',
        unique_key='source_customer_id',
        tags=['transunion','cdp','cdp_customer']
    )
}}
WITH
mw_sfmc_unsubs AS (
    SELECT * FROM {{ source('src_cdp_raw','mw_unsubs') }}
    QUALIFY
        ROW_NUMBER()
            OVER (PARTITION BY subscriberkey ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST)
        = 1
),

mw_sfmc_unsus_customers AS (
    SELECT
        subscriberkey AS customer_id,
        NULL AS loyalty_id,
        NULL AS uuid,
        NULL AS first_name,
        NULL AS middle_name,
        NULL AS last_name,
        emailaddress AS email,
        NULL AS primary_phone,
        NULL AS secondary_phone,
        NULL AS mobile_phone,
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
        'MW SFMC Unsubscribe' AS customer_source
    FROM
        mw_sfmc_unsubs
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['a.customer_source', 'a.customer_id']) }} AS source_customer_id,
    {{ native_customer_field_list_from('a') }},
    u.* EXCLUDE (
        file_name,
        subscriberkey,
        emailaddress,
        ingested_datetime
    )
FROM mw_sfmc_unsus_customers AS a
INNER JOIN mw_sfmc_unsubs AS u ON a.customer_id = u.subscriberkey
