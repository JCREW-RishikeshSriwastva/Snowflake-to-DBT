{{
    config(
        materialized='table',
        unique_key='source_customer_id',
        tags=['cdp_customer','cdp'],
        snowflake_warehouse="DBT_M_WH"
    )
}}


    /*
        fetch transactions with blank customerid from intermediate transaction header 
        which already has customer populated from hash matching and only transaction that still 
        have blank customerid are the ones left after hash-matching process
    */

WITH blank_customer_transaction AS(
    SELECT
        transaction_id,
        transaction_id_alt,
        transaction_date,
        customer_id,
        last_updated_datetime
    FROM {{ ref('int_cdp__jc_transaction_header_cust_match') }} t 
    WHERE (customer_id = '' OR customer_id IS NULL) 
),

-- fetch cdp payment method seed

pay_method AS(
    SELECT
    payment_method_id,
    payment_method_type
    FROM {{ ref('cdp_payment_methods') }}
),

   --fetch payment_method_xref values from raw file
initial_transaction_payment_xref AS(
    SELECT 
        transaction_id,
        transaction_id_alt,
        payment_method_id,
        sales_revenue,
        card_number_hash,
        card_holder_name,
        last_updated_datetime,
        {{ dbt_utils.generate_surrogate_key(['transaction_id','transaction_id_alt','card_number_hash','card_holder_name']) }} AS pk
    FROM {{ ref('stg_cdp__jc_transaction_payment_method_xref') }}

),

    /* 
        implement dedup to remove payment rows with same transactionid, transactionid_alt and cardnumberhash (hashed pk) 
        on all rows. Since other columns are not relevant for this scenario 
    */

transaction_payment_xref AS (
    SELECT *
    FROM initial_transaction_payment_xref
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY pk
                ORDER BY last_updated_datetime DESC NULLS LAST, card_holder_name DESC NULLS LAST
            )
        = 1
),


    /*
        inner join to filter out the transactions 
        with no payment linkage & if payment linked 
        then eliminate the ones with either no card_hash_number or no card_holder_name
    */

initial_transaction_join_payment AS (
    SELECT 
        bct.*,
        tpx.card_number_hash,
        tpx.card_holder_name,
        tpx.sales_revenue,
        pm.payment_method_type
    FROM blank_customer_transaction bct
    JOIN transaction_payment_xref tpx
    ON bct.transaction_id = tpx.transaction_id
    LEFT JOIN pay_method pm
    ON lower(tpx.payment_method_id) = lower(pm.payment_method_id)
    WHERE NULLIF(tpx.card_number_hash, '') IS NOT NULL
    AND NULLIF(tpx.card_holder_name, '') IS NOT NULL

),

/*
    CTE to dedup against different transactions sharing same cardnumberhash 
    since we want to create single customer against a cardnumberhash
*/
dedup_transaction_join_payment AS(
    SELECT *
    FROM initial_transaction_join_payment
     QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY card_number_hash
                ORDER BY last_updated_datetime DESC NULLS LAST
            )
        = 1
    ),

/*
    CTE to dedup against split transactions with same transaction having different cardnumberhash
    While deduping we prioritize if it's a card and then use greater sale revenue value for ties
    and finally cardnumberhash itself if there is a further tie

*/

dedup_split_transactions AS(
    SELECT *
    FROM dedup_transaction_join_payment
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY transaction_id
                ORDER BY 
                    CASE 
                        WHEN lower(payment_method_type) in('credit_card','debit_card') then 1
                        ELSE 2 END,
                    sales_revenue DESC NULLS LAST, card_number_hash
            )
        = 1
),

-- Create customers from dedup_transaction_join_payment list
create_customer AS(
    SELECT
    CONCAT('CC_',MD5(concat(card_number_hash, lower(card_holder_name)))) AS customer_id,
    transaction_id,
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
    last_updated_datetime,
    'Transaction Header' AS customer_source

    FROM dedup_split_transactions
),

--fetch customer fields and define a surrogate key for customer_id and customer_source combination.
final AS(
    SELECT 
    {{ dbt_utils.generate_surrogate_key(['customer_source', 'customer_id']) }} AS source_customer_id,
    transaction_id,
    {{ native_customer_field_list() }}
FROM create_customer
)

select * from final