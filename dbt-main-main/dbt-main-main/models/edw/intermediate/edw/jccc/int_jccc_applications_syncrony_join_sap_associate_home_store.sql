WITH syncrony AS (SELECT
        application_date,
        store_number,
        associate_number,
        CAST(application_entered AS INTEGER) AS application_entered,
        record_created_date,
        record_updated_date
    FROM {{ ref("stg_jccc__prd_jccc_store_ops")}}),
associates AS (SELECT
        home_store,
        sap_number
    FROM {{ ref("int_store_dedupe_associates") }})

SELECT
    syncrony.application_date,
    syncrony.store_number::TEXT as trans_store,
    CASE
        WHEN syncrony.associate_number = '0' THEN trans_store
        ELSE COALESCE(associates.home_store, trans_store)
    END AS home_store,
    CASE
        WHEN syncrony.associate_number = '0' THEN '00000000'
        ELSE CONCAT('00', syncrony.associate_number)
    END AS associate_number,
    syncrony.application_entered,
    syncrony.record_created_date,
    syncrony.record_updated_date,
    'syncrony' AS provider
FROM syncrony
LEFT JOIN associates
    ON CONCAT('00', syncrony.associate_number::TEXT) = associates.sap_number::TEXT