{{
    config(
        materialized='table',
        unique_key='transaction_id'
    )
}}

-- Base transactions after hash matching
WITH base_transactions AS (
    SELECT * 
    FROM {{ ref('int_cdp__mw_transaction_header_cust_match') }}
),

-- Customers from email-based transactions (already hashed)
customer_from_transaction AS (
    SELECT 
        DISTINCT
        customer_id,
        transaction_id
    FROM {{ ref('int_cdp__mw_customer_transaction') }}
),

-- Customers created from null transactions (synthetic CC_ customers)
customer_from_null_transaction AS (
    SELECT 
        customer_id,
        transaction_id
    FROM {{ ref('int_cdp__mw_customer_null_transaction') }}
),

-- Enrich base transactions with customer IDs and tracking
final AS (
    SELECT 
        bt.transaction_id,
        bt.transaction_id_alt,
        bt.transaction_type,
        bt.transaction_date,
        /*
            Standardize customer_id: prioritize transformed emails, then CC_, then original
            This is because int_cdp__mw_transaction_header_cust_match is upstream 
            and hence doesn't have context on email customer_id  and CC_ customer_id.
        */
        COALESCE(
            ct.customer_id,            -- Priority 1: Hashed email format
            cnt.customer_id,           -- Priority 2: Synthetic CC_ format
            bt.customer_id             -- Priority 3: Original (non-email IDs like loyalty)
        ) AS customer_id,
        
        /*
         Track enrichment source: hash_match takes precedence for lineage tracking
         So if hash_match resulted in email type customer_id being mapped to transaction
         it'll be hash_match type even if later in custoemr_transaction if got converted to CC_

        */
        CASE 
            WHEN bt.is_hash_match = 'Y' THEN 'hash_match'
            WHEN ct.customer_id IS NOT NULL THEN 'email_customer'
            WHEN cnt.customer_id IS NOT NULL THEN 'synthetic_customer'
            WHEN bt.customer_id IS NOT NULL THEN 'source'
            ELSE NULL
        END AS customer_enrichment_source,
        bt.store_id,
        bt.employee_id,
        bt.private_label_card_label,
        bt.delivery_type,
        bt.brand,
        bt.loyalty_points_earned,
        bt.loyalty_flag,
        bt.loyalty_tier,
        bt.loyalty_points_redeemed,
        bt.loyalty_points_redeemed_flag,
        bt.rewards_redeemed,
        bt.rewards_codes,
        bt.offers_redeemed,
        bt.offers_pos_codes,
        bt.shopped_event_flag,
        bt.last_touch_channel,
        bt.last_touch_subschanel,
        bt.delete_flag,
        bt.tracking_code,
        bt.initiative,
        bt.campaign,
        bt.source,
        bt.last_updated_datetime
    FROM base_transactions bt
    LEFT JOIN customer_from_transaction ct
        ON bt.transaction_id = ct.transaction_id
    LEFT JOIN customer_from_null_transaction cnt
        ON bt.transaction_id = cnt.transaction_id
)

SELECT * FROM final

