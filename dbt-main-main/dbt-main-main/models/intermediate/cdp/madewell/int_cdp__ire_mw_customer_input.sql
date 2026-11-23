{{
    config(
        materialized='table',
        tags=['transunion','cdp','cdp_customer'],
        snowflake_warehouse="DBT_M_WH"
    )
}}

WITH 
customer AS (
    SELECT * FROM {{ ref('int_cdp__mw_customer') }} WHERE customer_id IS NOT NULL
),

address_xref AS (
    SELECT * FROM {{ ref('int_cdp__mw_customer_address_xref') }}
),

customer_address AS (
    SELECT * FROM {{ ref('int_cdp__mw_address') }}
),

customer_address_xref_join AS(
    SELECT *
    FROM address_xref a
    JOIN customer_address c
    ON a.address_id = c.address_id
    WHERE c.address_type = 'BILLING'

),

batch_check AS (
    SELECT * FROM {{ ref('stg_transunion_ire_share__mw_manual_output') }}
),

invalid_customer_name AS (
    SELECT * FROM {{ ref('cdp_customer_name_blacklist') }}
),

invalid_customer_email AS (
    SELECT * FROM {{ ref('cdp_customer_email_blacklist') }} 
),

customer_info_joined AS (
    SELECT  
        c.customer_id,
        c.last_updated_datetime,
        c.customer_source,
        COALESCE(c.primary_phone,'') AS phone1,
        COALESCE(c.secondary_phone,'') AS phone2,
        COALESCE(c.mobile_phone,'') AS phone3,
                CASE WHEN 
                EXISTS (SELECT 1 FROM invalid_customer_email ceb 
                        WHERE lower(c.email) LIKE ceb.invalid_email_leading||'%')
                OR 
                EXISTS (SELECT 1 FROM invalid_customer_email ceb 
                        WHERE lower(c.email) LIKE '%'||ceb.invalid_email_trailing)
                OR c.email IS NULL
             THEN ''
             ELSE c.email
        END AS email,
        CASE WHEN 
                EXISTS (SELECT 1 FROM invalid_customer_name cnb 
                        WHERE lower(c.first_name) = lower(cnb.invalid_name))
                OR (length(c.first_name) = 32 AND c.first_name REGEXP '^[0-9a-fA-F]+$')
                OR c.first_name IS NULL
             THEN ''
             ELSE c.first_name
        END AS first_name,
        CASE WHEN 
                EXISTS (SELECT 1 FROM invalid_customer_name cnb 
                        WHERE lower(c.middle_name) = lower(cnb.invalid_name))
                OR (length(c.middle_name) = 32 AND c.middle_name REGEXP '^[0-9a-fA-F]+$')
                OR c.middle_name IS NULL
             THEN ''
             ELSE c.middle_name
        END AS middle_name,
        CASE WHEN 
                EXISTS (SELECT 1 FROM invalid_customer_name cnb 
                        WHERE lower(c.last_name) = lower(cnb.invalid_name)) -- matching invalid pattern
                OR (length(c.last_name) = 32 AND c.last_name REGEXP '^[0-9a-fA-F]+$') -- matching hex
                OR c.last_name IS NULL
             THEN ''
             ELSE c.last_name
        END AS last_name,
        COALESCE(x.street_address_1,'') AS street_address_1,
        COALESCE(x.street_address_2,'') AS street_address_2,
        COALESCE(x.city, '') AS city,
        COALESCE(x.state, '') AS state,
        COALESCE(SUBSTR(x.zip_code, 1, 5), '') AS zip_code,
        COALESCE(x.zip_code_extension,SUBSTR(x.zip_code, 7, 4),'') AS zip_code_extension,
        CASE 
            WHEN x.zip_code IS NOT NULL 
            THEN zip_code||zip_code_extension
            ELSE ''
        END AS zip_code_extended,
        IFF(COALESCE(c.primary_phone, c.secondary_phone, c.mobile_phone,'') = '', 1, 0) AS invalid_phone,
        IFF(COALESCE(c.email,'') = '', 1, 0) AS invalid_email,
        IFF(COALESCE(c.first_name, '') = '', 1, 0) AS invalid_first_name,
        IFF(COALESCE(c.last_name, '') = '', 1, 0) AS invalid_last_name,
        IFF(COALESCE(c.middle_name, '') = '', 1, 0) AS invalid_middle_name,
        IFF(COALESCE(x.street_address_1,'') = '',1 ,0) AS invalid_address_1,
        IFF(COALESCE(x.street_address_1,'') = '',1 ,0) AS invalid_address_2,
        IFF(COALESCE(x.city,'') = '',1 ,0) AS invalid_city,
        IFF(COALESCE(x.state,'') = '',1 ,0) AS invalid_state,
        IFF(zip_code_extended = '',1 ,0) AS invalid_zip_code,
        invalid_phone + invalid_email +
        invalid_first_name + invalid_last_name + invalid_middle_name + 
        invalid_address_1 + invalid_address_2 + invalid_city + invalid_state + invalid_zip_code AS invalid_field_count
    FROM 
        customer c
    LEFT JOIN 
        customer_address_xref_join x 
        ON  x.customer_id = c.customer_id
    --LEFT JOIN 
    --    customer_address a
    --    ON x.address_id = a.address_id
    LEFT JOIN 
        batch_check bc 
        ON  UPPER(bc.crm_record_id) = UPPER(c.customer_id||'__'||NVL(x.street_address_1,'')||NVL(x.street_address_2,'')||NVL(x.city,'')||NVL(x.state,'')||NVL(x.zip_code,'')||NVL(x.zip_code_extension,''))
    WHERE 
        bc.crm_record_id IS NULL
        AND invalid_field_count < 10
),

base_cte AS (
    SELECT
        customer_source,
        customer_id,
        first_name,
        middle_name,
        last_name,
        email,
        phone1,
        phone2,
        phone3,
        street_address_1,
        street_address_2,
        city,
        state,
        zip_code,
        zip_code_extension,
        last_updated_datetime,
        customer_id||'__'||NVL(street_address_1,'')||NVL(street_address_2,'')||NVL(city,'')||NVL(state,'')||NVL(zip_code,'')||NVL(zip_code_extension,'')AS crm_record_id
    FROM 
        customer_info_joined
    QUALIFY ROW_NUMBER() OVER (PARTITION BY crm_record_id ORDER BY last_updated_datetime DESC) = 1
)
SELECT
    b.*
FROM 
    base_cte b