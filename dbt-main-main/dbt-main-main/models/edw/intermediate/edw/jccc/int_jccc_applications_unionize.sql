SELECT
    calendar_day,
    trans_store,
    home_store,
    associate_number,
    number_of_applications,
    record_created_date,
    record_updated_date,
    provider
FROM {{ ref('int_jccc_applications_alliance_join_sap_associate_home_store') }}
UNION ALL
SELECT
    application_date as calendar_day,
    trans_store,
    home_store,
    associate_number,
    application_entered as number_of_applications,
    record_created_date,
    record_updated_date,
    provider
FROM {{ ref('int_jccc_applications_syncrony_join_sap_associate_home_store') }}
