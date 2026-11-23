
WITH alliance AS (SELECT
        calendar_day,
        store_number,
        associate_number,
        distribution_channel,
        CAST(number_of_applications AS INTEGER) AS number_of_applications,
        updated_at
    FROM {{ ref("stg_edw__t_alliance") }} 
    WHERE rt_posproc = 'ZNQC' AND calendar_day >= DATE('20230101', 'YYYYMMDD')),
associates AS (SELECT
        home_store,
        sap_number
    FROM {{ ref("int_store_dedupe_associates") }})

SELECT
    alliance.calendar_day,
    alliance.store_number::TEXT AS trans_store,
    COALESCE(associates.home_store, trans_store) AS home_store,
    alliance.associate_number,
    alliance.number_of_applications,
    alliance.updated_at AS record_created_date,
    alliance.updated_at AS record_updated_date,
    'Bread Financial' AS provider
FROM alliance
LEFT JOIN associates
    ON alliance.associate_number = associates.sap_number
