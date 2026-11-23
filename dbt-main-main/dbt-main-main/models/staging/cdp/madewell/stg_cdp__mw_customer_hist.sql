{{
    config(
        materialized='view',
        unique_key='source_customer_id',
        tags=['transunion','cdp','cdp_customer']
    )
}}
WITH
min_rowcreated AS (
    SELECT sourcecustomernumber, MIN(rowcreated) AS rowcreated
    FROM {{ source('src_cdp_raw','customer_mw_cdp') }}
    GROUP BY sourcecustomernumber
),

customer_raw AS (
    SELECT * REPLACE (
        TO_VARCHAR(ALWAYSTOBEMAILED) AS ALWAYSTOBEMAILED,
        TO_VARCHAR(EMPLOYEEFLAG) AS EMPLOYEEFLAG
    )
    FROM {{ source('src_cdp_raw','customer_mw_cdp') }}
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY sourcecustomernumber ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
            )
        = 1
),

ag1_customer AS (
    SELECT
        cr.sourcecustomernumber AS customer_id,
        cr.loyaltyid AS loyalty_id,
        cr.uuid,
        cr.firstname AS first_name,
        cr.middlename AS middle_name,
        cr.lastname AS last_name,
        cr.email,
        cr.primaryphone AS primary_phone,
        cr.secondaryphone AS secondary_phone,
        cr.mobilephone AS mobile_phone,
        cr.birthmonth AS birth_month,
        cr.birthday AS birth_day,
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
        cr.ingested_datetime AS last_updated_datetime,
        COALESCE(LEFT(cr.sourcecustomernumber, 3),'MW AG1 Customer') AS customer_source,
        cr.bm_cust_nbr,
        mrc.rowcreated
    FROM
        customer_raw cr
    INNER JOIN min_rowcreated mrc ON cr.sourcecustomernumber = mrc.sourcecustomernumber
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['a.customer_source', 'a.customer_id']) }} AS source_customer_id,
    {{ native_customer_field_list_from('a') }},
    a.bm_cust_nbr,
    a.rowcreated,
    cr.* EXCLUDE (
        file_name,
        sourcecustomernumber,
        loyaltyid,
        uuid,
        firstname,
        middlename,
        lastname,
        email,
        primaryphone,
        secondaryphone,
        mobilephone,
        birthmonth,
        birthday,
        ingested_datetime,
        bm_cust_nbr,
        rowcreated
    )
FROM ag1_customer AS a
INNER JOIN customer_raw AS cr ON a.customer_id = cr.sourcecustomernumber
