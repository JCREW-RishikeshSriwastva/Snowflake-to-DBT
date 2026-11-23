/*
    Control report: previous store_associates pipeline vs current mart.

    Old = stg_edw__store_director_roster_info (EDW.ANALYTICS) through the
    pre-DA-4744 int_store_dedupe_associates logic (all analytics rows, DATE()
    in staging, ROW_NUMBER dedupe, synthetic HOUSE row).
    New = store_associates (WORKDAY.RAW latest S3 file). home_store is not
    recast here so a type change in the mart is visible.

    PK = sap_number.
*/

{% set old_store_associates %}

    WITH source AS (

        SELECT
            employee_id,
            first_name,
            last_name,
            store_number,
            job_profile,
            email_primary_work,
            employee_status,
            terminate_date,
            time_type
        FROM {{ ref('stg_edw__store_director_roster_info') }}

    ),

    workday_associates AS (

        SELECT
            CONCAT('00', COALESCE(employee_id, '')) AS sap_number,
            COALESCE(RIGHT(employee_id, 6), '') AS sap_number_6_digit_key,
            CASE
                WHEN employee_id = '000000' THEN 'HOUSE'
                ELSE CONCAT(first_name, ' ', last_name)
            END AS associate_name,
            store_number::STRING AS home_store,
            CASE
                WHEN employee_id = '000000' THEN 'HOUSE'
                ELSE job_profile
            END AS job_title,
            UPPER(email_primary_work) AS email_address,
            CASE
                WHEN job_profile = 'Store Director' THEN 1
                WHEN job_profile = 'Associate Manager' THEN 2
                WHEN job_profile = 'Assistant Manager' THEN 3
                ELSE 4
            END AS job_title_sort,
            ROW_NUMBER() OVER (
                PARTITION BY CONCAT('00', COALESCE(employee_id, ''))
                ORDER BY employee_id
            ) AS row_num,
            CASE
                WHEN employee_status = 'Active' AND terminate_date IS NULL THEN FALSE
                ELSE TRUE
            END AS withdrawn_associates_flag,
            time_type
        FROM source

    )

    SELECT
        sap_number,
        sap_number_6_digit_key,
        associate_name,
        home_store,
        job_title,
        email_address,
        job_title_sort,
        withdrawn_associates_flag,
        time_type
    FROM workday_associates
    WHERE row_num = 1

    UNION ALL

    SELECT
        '00000000' AS sap_number,
        '000000' AS sap_number_6_digit_key,
        'HOUSE' AS associate_name,
        NULL AS home_store,
        'HOUSE' AS job_title,
        NULL AS email_address,
        4 AS job_title_sort,
        FALSE AS withdrawn_associates_flag,
        NULL AS time_type

{% endset %}

{% set new_store_associates %}

    SELECT
        sap_number,
        sap_number_6_digit_key,
        associate_name,
        home_store,
        job_title,
        email_address,
        job_title_sort,
        withdrawn_associates_flag,
        time_type
    FROM {{ ref('store_associates') }}

{% endset %}

{{
    audit_helper.compare_queries(
        a_query=old_store_associates,
        b_query=new_store_associates,
        primary_key='sap_number',
        summarize=true
    )
}}
