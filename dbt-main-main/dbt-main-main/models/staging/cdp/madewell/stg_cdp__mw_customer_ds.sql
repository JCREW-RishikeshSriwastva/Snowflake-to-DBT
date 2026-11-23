{{
    config(
        materialized='view',
        unique_key='source_customer_id',
        tags=['cdp','cdp_customer']
    )
}}
WITH
ds_mw_file AS (
    SELECT * FROM {{ source('src_cdp_raw','data_science_customer_mw_temp') }}
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY mastercustomerid ORDER BY ingested_datetime DESC NULLS LAST
            )
        = 1
),

ds_mw_customer AS (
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
        c_ds_churnsegmentmw AS ds_churn_segment,
        c_ds_clvrevenue1yearmw AS ds_clv_revenue_one_year,
        c_ds_clvprofit1yearmw AS clv_profit_one_year,
        c_ds_discountsensitivitysegmentmw AS ds_discount_sensitivity_segment,
        c_ds_departmentaffinity1mw AS ds_department_affinity_1,
        c_ds_departmentaffinity2mw AS ds_department_affinity_2,
        c_ds_departmentaffinity3mw AS ds_department_affinity_3,
        c_ds_classaffinity1mw AS ds_class_affinity_1,
        c_ds_classaffinity2mw AS ds_class_affinity_2,
        c_ds_classaffinity3mw AS ds_class_affinity_3,
        c_ds_headroommw AS ds_head_room,
        c_ds_personamw AS ds_persona,
        c_ds_flex1mw AS ds_flex_1,
        c_ds_flex2mw AS ds_flex_2,
        c_ds_flex3mw AS ds_flex_3,
        c_ds_flex4mw AS ds_flex_4,
        c_ds_flex5mw AS ds_flex_5,
        ingested_datetime AS last_updated_datetime,
        'DS Model MW' AS customer_source
    FROM
        ds_mw_file
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['customer_source', 'customer_id']) }} AS source_customer_id,
    {{ native_customer_field_list() }}
FROM ds_mw_customer