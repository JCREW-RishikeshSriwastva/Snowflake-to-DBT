{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH RECURSIVE
all_match_pairs AS (
    SELECT * FROM {{ ref('int_cdp__ire_mw_match_pairs_union') }}
),

edges AS (
    SELECT customer_id_1 AS node, customer_id_2 AS neighbor FROM all_match_pairs
    UNION
    SELECT customer_id_2 AS node, customer_id_1 AS neighbor FROM all_match_pairs
),

parent_map AS (
    SELECT node, MIN(LEAST(node, neighbor)) AS parent
    FROM edges
    GROUP BY node
),

resolved(customer_id, individual_id, lvl) AS (
    SELECT node, parent, 0
    FROM parent_map

    UNION ALL

    SELECT r.customer_id, p.parent, r.lvl + 1
    FROM resolved r
    INNER JOIN parent_map p ON r.individual_id = p.node
    WHERE p.parent < r.individual_id
      AND r.lvl < 100
),

matched_customers AS (
    SELECT customer_id, MIN(individual_id) AS individual_id
    FROM resolved
    GROUP BY customer_id
),

all_customers AS (
    SELECT customer_id, MIN(rowcreated) AS rowcreated
    FROM {{ ref('int_cdp__ire_mw_base') }}
    GROUP BY customer_id
),

unmatched_customers AS (
    SELECT ac.customer_id, ac.customer_id AS individual_id
    FROM all_customers ac
    LEFT JOIN matched_customers mc ON ac.customer_id = mc.customer_id
    WHERE mc.customer_id IS NULL
),

all_resolved AS (
    SELECT customer_id, individual_id FROM matched_customers
    UNION ALL
    SELECT customer_id, individual_id FROM unmatched_customers
),

oldest_per_group AS (
    SELECT
        ar.individual_id AS group_id,
        ar.customer_id AS new_individual_id
    FROM all_resolved ar
    INNER JOIN all_customers ac ON ar.customer_id = ac.customer_id
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY ar.individual_id
        ORDER BY ac.rowcreated ASC NULLS LAST, ar.customer_id ASC
    ) = 1
)

SELECT
    ar.customer_id,
    opg.new_individual_id AS individual_id
FROM all_resolved ar
INNER JOIN oldest_per_group opg ON ar.individual_id = opg.group_id
