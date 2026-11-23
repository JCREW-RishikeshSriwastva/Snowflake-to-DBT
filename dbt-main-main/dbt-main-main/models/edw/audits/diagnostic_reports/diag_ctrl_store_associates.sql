{{
    config(
        materialized='view',
        enabled=false
    )
}}

/*
    Diagnostic companion to ctrl_store_associates.

    Usage in the dbt Cloud IDE:
      Preview as-is → Report 4: high-level summary (Matches / Mismatches / In old not new / Not in old in new)

      Swap the final SELECT to one of the lines below for other reports:

        select * from diag_per_pk
            Report 1 — one row per failing pk; status label + mismatch_detail object
            containing only the columns that differ: { "col": { "A": old, "B": new }, ... }

        select * from diag_per_column
            Report 2 — one row per column; count_pk_mismatches and count_is_only_mismatch
            (how many pks fail on this column alone), ordered by count desc

        select * from diag_column_detail where column_name = '<col>'
            Report 3 — old_state_value vs. new_state_value for a specific column,
            one row per pk that mismatches on that column

    When diagnosing a production failure, enable dbt Cloud defer so that ref() resolves
    to production artifacts if upstream models have not been built in your dev schema.

    Old = stg_edw__store_director_roster_info (EDW.ANALYTICS) through pre-DA-4744 logic.
    New = store_associates (WORKDAY.RAW latest S3 file). home_store is not recast here.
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
    ctrl_diagnostics(
        a_query=old_store_associates,
        b_query=new_store_associates,
        primary_key='sap_number',
        columns=[
            'sap_number_6_digit_key',
            'associate_name',
            'home_store',
            'job_title',
            'email_address',
            'job_title_sort',
            'withdrawn_associates_flag',
            'time_type'
        ]
    )
}}
