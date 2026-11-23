{{
    config(
        materialized='table',
        tags=['cdp_customer','cdp']
    )
}}

WITH source AS (
    SELECT *
    FROM {{ ref('int_cdp__mw_transaction_header_cust_match') }}

),

transaction_header AS (
    SELECT 
        customer_id,
        MIN(transaction_date) AS customer_first_intro_date,
        MAX(last_updated_datetime) AS last_updated_datetime
    FROM source
    WHERE customer_id IS NOT NULL
    GROUP BY 1
),

customer_from_transaction AS (
    SELECT 
        {{ transaction_customer_field_list()}}
    FROM
        transaction_header t 
    WHERE 
        t.customer_id LIKE '%@%'
),

customer_transaction_mapper AS (
    SELECT
        MD5(UPPER(customer_id)) AS customer_id,
        transaction_id
    FROM source
    WHERE customer_id LIKE '%@%'

)

SELECT
    {{ dbt_utils.generate_surrogate_key(['customer_source', 'cf.customer_id']) }} AS source_customer_id,
    customer_source,
    cm.customer_id,
    cm.transaction_id,
    loyalty_id,
    uuid,
    first_name,
    middle_name,
    last_name,
    email,
    primary_phone,
    secondary_phone,
    mobile_phone,
    birth_month,
    birth_day,
    do_not_mail,
    always_mail,
    do_not_rent,
    ds_churn_segment,
    ds_clv_revenue_one_year,
    clv_profit_one_year,
    ds_discount_sensitivity_segment,
    ds_department_affinity_1,
    ds_department_affinity_2,
    ds_department_affinity_3,
    ds_class_affinity_1,
    ds_class_affinity_2,
    ds_class_affinity_3,
    ds_head_room,
    ds_persona,
    ds_flex_1,
    ds_flex_2,
    ds_flex_3,
    ds_flex_4,
    ds_flex_5,
    last_updated_datetime
FROM customer_from_transaction cf
JOIN customer_transaction_mapper cm
ON cf.customer_id = cm.customer_id
