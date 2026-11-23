{{
    config(
        materialized='view',
        unique_key='source_customer_id',
        tags=['cdp_customer','cdp']
    )
}}
WITH
ds_jc_file AS (
    SELECT * FROM {{ source('src_cdp_raw','data_science_customer_jc_temp') }}
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY mastercustomerid ORDER BY ingested_datetime DESC NULLS LAST
            )
        = 1
),

ds_jc_customer AS (
    SELECT
        mastercustomerid AS customer_id,
        NULL AS loyalty_id,
        NULL AS uuid,
        NULL AS first_name,
        NULL AS middle_name,
        NULL AS last_name,
        NULL AS email,
        NULL AS primary_phone,
        NULL AS secondary_phone,
        NULL AS mobile_phone,
        NULL AS birth_month,
        NULL AS birth_day,
        NULL AS do_not_mail,
        NULL AS always_mail,
        NULL AS do_not_rent,
        c_ds_churnsegmentjc AS ds_churn_segment,
        c_ds_clvrevenue1yearjc AS ds_clv_revenue_one_year,
        c_ds_clvprofit1yearjc AS clv_profit_one_year,
        c_ds_discountsensitivitysegmentjc AS ds_discount_sensitivity_segment,
        c_ds_departmentaffinity1jc AS ds_department_affinity_1,
        c_ds_departmentaffinity2jc AS ds_department_affinity_2,
        c_ds_departmentaffinity3jc AS ds_department_affinity_3,
        c_ds_classaffinity1jc AS ds_class_affinity_1,
        c_ds_classaffinity2jc AS ds_class_affinity_2,
        c_ds_classaffinity3jc AS ds_class_affinity_3,
        c_ds_headroomjc AS ds_head_room,
        c_ds_personajc AS ds_persona,
        c_ds_flex1jc AS ds_flex_1,
        c_ds_flex2jc AS ds_flex_2,
        c_ds_flex3jc AS ds_flex_3,
        c_ds_flex4jc AS ds_flex_4,
        c_ds_flex5jc AS ds_flex_5,
        ingested_datetime AS last_updated_datetime,
        'DS Model JC' AS customer_source
    FROM
        ds_jc_file
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['customer_source', 'customer_id']) }} AS source_customer_id,
    {{ native_customer_field_list() }}
FROM ds_jc_customer