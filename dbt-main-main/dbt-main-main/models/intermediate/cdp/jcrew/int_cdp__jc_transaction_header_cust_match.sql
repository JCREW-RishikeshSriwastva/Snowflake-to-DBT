{{
    config(
        materialized='table',
        unique_key='transaction_id'
    )
}}

-- fetching the transaction header rows from staging
WITH
transaction_header AS (
    SELECT {{ dbt_utils.star(from=ref('stg_cdp__jc_transaction_header')) }}
    FROM {{ ref('stg_cdp__jc_transaction_header') }}
       
),

--fetch ALL payment_method_xref records from raw file
transaction_payment_xref AS(
    SELECT 
        {{ dbt_utils.star(from=ref('stg_cdp__jc_transaction_payment_method_xref')) }}
    FROM {{ ref('stg_cdp__jc_transaction_payment_method_xref') }}
),

--join transaction and payment
transaction_join_payment AS(
    SELECT
        th.*,
        tp.card_number_hash
    FROM transaction_header th
    LEFT JOIN transaction_payment_xref tp
    ON th.transaction_id = tp.transaction_id
),


    /* 
        self join the cte joined in previous step
        This join happens on matching hash_numbers and avoids null customers in second table
        This way for each transaction within the matching hash group we have the (if)available non null customerid
        We aren't considering transactions older than 36 months for hashmatching

    */
dupes as (
    SELECT 
        tp1.card_number_hash,
        tp1.transaction_id,
        /*-- transaction_date_internal variable to be used for dedup later 
        so that while doing hash-match we pick customer linked to latest transaction*/
        tp2.transaction_date AS transaction_date_internal, 
        tp2.customer_id
    FROM transaction_join_payment tp1
    JOIN transaction_join_payment tp2
    ON UPPER(tp1.card_number_hash) = UPPER(tp2.card_number_hash)
    AND tp2.customer_id is not null
    WHERE (cast(transaction_date_internal AS date) BETWEEN DATEADD(MONTH, -36, CURRENT_DATE()) AND DATEADD(MONTH, 36, CURRENT_DATE))
),


    /*
        recreate the transaction header using its initial version and left joining with the self joined cte in previous step
        This keeps the original fields of transaction intact and only populates the null customerid
        on the basis of case statement.
        We also have an additional transaction_date_internal variable which we eliminate after dedup CTE.

    */
    
recreate_transaction_header as(
    SELECT 
        tp.transaction_id,
        transaction_id_alt,
        transaction_type,
        transaction_date,
        transaction_date_internal,
        case when tp.customer_id is null 
             then d.customer_id
             else tp.customer_id
        end as customer_id,
        case when tp.customer_id is NULL AND d.customer_id is not null
             then 'Y'
             else 'N'
        END AS is_hash_match,        
        store_id,
        employee_id,
        private_label_card_label,
        delivery_type,
        brand,
        loyalty_points_earned,
        loyalty_flag,
        loyalty_tier,
        loyalty_points_redeemed,
        loyalty_points_redeemed_flag,
        rewards_redeemed,
        rewards_codes,
        offers_redeemed,
        offers_pos_codes,
        shopped_event_flag,
        last_touch_channel,
        last_touch_subschanel,
        delete_flag,
        tracking_code,
        initiative,
        campaign,
        source,
        last_updated_datetime
    FROM transaction_join_payment tp
    LEFT JOIN dupes d
    ON tp.transaction_id = d.transaction_id
),

--remove duplicates
dedup as(
    SELECT * from recreate_transaction_header
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY transaction_id
                ORDER BY transaction_date_internal DESC NULLS LAST
            )
        = 1

)
select * EXCLUDE(transaction_date_internal) from dedup



/*tests
SELECT 
    A.transaction_id,
    A.customer_id AS customer_id_in_table_A,
    B.customer_id AS customer_id_in_table_B
FROM 
    transaction_header A
JOIN 
    dedup B ON A.transaction_id = B.transaction_id
WHERE 
    A.customer_id != B.customer_id
    OR (A.customer_id IS NULL AND B.customer_id IS NOT NULL)
    OR (A.customer_id IS NOT NULL AND B.customer_id IS NULL)


/*
where transaction_id in
('001000022024110500102000000000019221',
'001000022024122200021000000000018750',
'001000022024120600001000000000013255') 

# Query to find out transactions which had null customer but we found out customers via payment-hash group check */

/*select transaction_header.transaction_id, transaction_header.customer_id, dedup.customer_id 
from transaction_header join dedup 
on transaction_header.transaction_id = dedup.transaction_id
where transaction_header.customer_id is null 
and dedup.customer_id is not null
--*/


