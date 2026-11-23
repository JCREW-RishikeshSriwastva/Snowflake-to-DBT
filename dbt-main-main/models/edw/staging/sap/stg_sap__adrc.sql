/*
    Co we use the adrc table for other purposes in SAP? If so we need to rename some columns 
     and break out the info for stores in here to an intermediate table
*/
WITH

source AS (

    SELECT * FROM {{ source('sap', 'adrc_v') }}

),

renamed AS (

    SELECT
        addrnumber AS address_number,
        name1 AS store_name,
        name2,
        city1 AS city,
        city2,
        home_city,
        region AS state,
        regiogroup AS region_group,
        house_num1,
        location,
        langu AS store_language,
        tel_number AS telephone_number,
        fax_number,
        time_zone,
        glchangetime AS last_synced_at,
        street,
        post_code1 as postal_code,
        country as country_code,
        CASE WHEN city2 NOT IN
                ('Outside Jakarta', 'CALIFORNIA', 'Manila', 'Hunghom', 'Centrical section', 'Space D502')
                THEN SUBSTR(city2, 1, 3)
            ELSE ''
        END AS district_code,
        TRIM(SUBSTR(home_city, 1, 3)) AS region_code,
        UPPER(SUBSTR(home_city, 6)) AS region,
        CASE WHEN house_num1 <> '' THEN (CONCAT(TRIM(house_num1), ' ', TRIM(street)))
            ELSE TRIM(street)
        END AS store_address,
        CASE WHEN (location <> '') THEN SUBSTR(location, 1, 2)
            ELSE SUBSTR(home_city, 1, 2)
        END AS sub_region_code,
        (CASE
            WHEN home_city IS NULL THEN NULL
            WHEN home_city = '' THEN ''
            WHEN (SUBSTR(home_city, 6)) = 'Clearance Stores' THEN NULL
            WHEN UPPER(SUBSTR(location, 6))
                IN (
                    'MID-ATLANTIC - FACTORY',
                    'WEST DR - FACTORY',
                    'CLOSED SUB-REGION JC02',
                    'WEST COAST - FACTORY',
                    'NORTH - FACTORY',
                    'EAST DR - FACTORY',
                    'EAST DR - MADEWELL',
                    'TEXAS/CENTRAL'
                ) THEN UPPER(SUBSTR(location, 6))
            WHEN UPPER(SUBSTR(home_city, 6)) = 'CLOSED REGION JC02' THEN 'SUB - CLOSED REGION JC02'
            WHEN UPPER(SUBSTR(home_city, 6)) = 'WEST - FACTORY' THEN 'WEST DR - FACTORY'
            WHEN UPPER(SUBSTR(home_city, 6)) = 'CLOSED REGION CA01' THEN 'SUB - CLOSED REGION CA01'
            WHEN (SUBSTR(home_city, 6)) = 'Not Used' THEN NULL
            ELSE CONCAT('SUB - ', UPPER((SUBSTR(home_city, 6))))
        END) AS sub_region
    FROM source

)

SELECT * FROM renamed
