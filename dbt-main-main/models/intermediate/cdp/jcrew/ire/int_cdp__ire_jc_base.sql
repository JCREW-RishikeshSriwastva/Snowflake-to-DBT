{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH
customer AS (
    SELECT c.*
    FROM {{ ref('int_cdp__jc_customer') }} AS c
    WHERE c.customer_id IS NOT NULL
),

address_xref AS (
    SELECT * FROM {{ ref('int_cdp__jc_customer_address_xref') }}
),

customer_address AS (
    SELECT * FROM {{ ref('int_cdp__jc_address') }}
),

invalid_customer_name AS (
    SELECT LOWER(invalid_name) AS invalid_name
    FROM {{ ref('cdp_customer_name_blacklist') }}
),

invalid_customer_email AS (
    SELECT * FROM {{ ref('cdp_customer_email_blacklist') }}
),

invalid_emails AS (
    SELECT DISTINCT c.customer_id
    FROM customer c
    CROSS JOIN invalid_customer_email ceb
    WHERE (ceb.invalid_email_leading IS NOT NULL AND ceb.invalid_email_leading != ''
           AND LOWER(c.email) LIKE ceb.invalid_email_leading || '%')
       OR (ceb.invalid_email_trailing IS NOT NULL AND ceb.invalid_email_trailing != ''
           AND LOWER(c.email) LIKE '%' || ceb.invalid_email_trailing)
),

customer_cleaned AS (
    SELECT
        c.customer_id,
        c.customer_source,
        c.uuid,
        c.loyalty_id,
        c.bm_cust_nbr,
        c.do_not_mail,
        c.last_updated_datetime,
        c.rowcreated,
        c.birth_month,
        c.birth_day,
        COALESCE(c.primary_phone, '') AS primary_phone,
        COALESCE(c.secondary_phone, '') AS secondary_phone,
        COALESCE(c.mobile_phone, '') AS mobile_phone,
        CASE
            WHEN c.email IS NULL THEN ''
            WHEN ie.customer_id IS NOT NULL THEN ''
            ELSE c.email
        END AS email,
        CASE
            WHEN c.first_name IS NULL THEN ''
            WHEN fn_bl.invalid_name IS NOT NULL THEN ''
            WHEN LENGTH(c.first_name) = 32 AND c.first_name REGEXP '^[0-9a-fA-F]+$' THEN ''
            ELSE c.first_name
        END AS first_name,
        CASE
            WHEN c.middle_name IS NULL THEN ''
            WHEN mn_bl.invalid_name IS NOT NULL THEN ''
            WHEN LENGTH(c.middle_name) = 32 AND c.middle_name REGEXP '^[0-9a-fA-F]+$' THEN ''
            ELSE c.middle_name
        END AS middle_name,
        CASE
            WHEN c.last_name IS NULL THEN ''
            WHEN ln_bl.invalid_name IS NOT NULL THEN ''
            WHEN LENGTH(c.last_name) = 32 AND c.last_name REGEXP '^[0-9a-fA-F]+$' THEN ''
            ELSE c.last_name
        END AS last_name
    FROM customer c
    LEFT JOIN invalid_emails ie ON c.customer_id = ie.customer_id
    LEFT JOIN invalid_customer_name fn_bl ON LOWER(c.first_name) = fn_bl.invalid_name
    LEFT JOIN invalid_customer_name mn_bl ON LOWER(c.middle_name) = mn_bl.invalid_name
    LEFT JOIN invalid_customer_name ln_bl ON LOWER(c.last_name) = ln_bl.invalid_name
),

xref_by_id AS (
    SELECT address_id, customer_id
    FROM address_xref
    WHERE customer_id NOT LIKE '%@%'
),

xref_by_email AS (
    SELECT address_id, LOWER(customer_id) AS email_lower
    FROM address_xref
    WHERE customer_id LIKE '%@%'
),

customer_deduped_by_email AS (
    SELECT customer_id, LOWER(email) AS email_lower
    FROM customer_cleaned
    WHERE email != ''
    QUALIFY ROW_NUMBER() OVER (PARTITION BY LOWER(email) ORDER BY last_updated_datetime DESC NULLS LAST) = 1
),

customer_address_links AS (
    SELECT c.customer_id, x.address_id
    FROM customer_cleaned c
    INNER JOIN xref_by_id x ON x.customer_id = c.customer_id

    UNION

    SELECT cde.customer_id, x.address_id
    FROM customer_deduped_by_email cde
    INNER JOIN xref_by_email x ON x.email_lower = cde.email_lower
)

SELECT
    c.*,
    COALESCE(a.street_address_1, '') AS street_address_1,
    COALESCE(a.street_address_2, '') AS street_address_2,
    COALESCE(a.city, '') AS city,
    COALESCE(a.state, '') AS state,
    COALESCE(SUBSTR(a.zip_code, 1, 5), '') AS zip_code,
    COALESCE(a.zip_code_extension, SUBSTR(a.zip_code, 7, 4), '') AS zip_code_extension,
    COALESCE(a.country, '') AS country,
    COALESCE(a.country_code, '') AS country_code,
    COALESCE(a.address_type, '') AS address_type,
    COALESCE(a.store_flag, '') AS store_flag
FROM customer_cleaned c
LEFT JOIN customer_address_links cal ON c.customer_id = cal.customer_id
LEFT JOIN customer_address a ON cal.address_id = a.address_id
