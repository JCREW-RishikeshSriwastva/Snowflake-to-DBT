WITH

source AS (

    SELECT * FROM {{ source('sap', 't001w_v') }}

),

renamed AS (

    SELECT
        werks AS store_number,
        kunnr AS customer_id,
        fabkl AS factcal_id,
        stras AS house_number_street,
        pstlz AS postal_code,
        ekorg AS purchasing_org,
        vkorg AS sales_org,
        land1 AS country,
        adrnr AS address_number,
        vtweg AS distribution_channel,
        vlfkz AS store_category,
        glchangetime AS last_synced_at,
        regio AS region,
        (CASE WHEN sales_org = 'S200' THEN 'JC02'
            ELSE sales_org
        END) AS comp_code,
        (CASE WHEN sales_org = 'S200' THEN 'J.Crew Sales Org'
            WHEN sales_org = 'FR01' THEN 'J.Crew France'
            WHEN sales_org IN ('HK01', 'HK05') THEN 'J.Crew Hong Kong'
            WHEN sales_org = 'UK01' THEN 'J.Crew UK'
            WHEN sales_org = 'CA01' THEN 'J.Crew Canada'
        END) AS sales_org_name,
        CASE WHEN distribution_channel = 'F4' THEN 'Factory'
            WHEN distribution_channel = 'R3' THEN 'Retail'
            WHEN distribution_channel = 'W4' THEN 'Wholesale Factory'
            WHEN distribution_channel = 'W6' THEN 'Wholesale Madewell'
            WHEN distribution_channel = 'W3' THEN 'Wholesale JCrew'
            WHEN distribution_channel = 'R6' THEN 'Madewell'
            WHEN distribution_channel = 'I4' THEN 'Factory.com'
            WHEN distribution_channel = 'I6' THEN 'Madewell.com'
            WHEN distribution_channel = 'R5' THEN 'Retail Crewcuts'
            WHEN distribution_channel = 'I5' THEN 'Internet Crewcuts'
            WHEN distribution_channel = 'I0' THEN 'Direct'
            WHEN (distribution_channel = 'F6' AND werks = 'LBFM') THEN 'Factory "M"'
            WHEN distribution_channel = 'F6' THEN 'Factory'
        END AS distribution_channel_name
    FROM source
    WHERE to_varchar(werks) not in ('0001','411M')

)

SELECT * FROM renamed
