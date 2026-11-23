WITH workday_associates AS (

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
        CASE
            WHEN employee_status = 'Active' AND terminate_date IS NULL THEN FALSE
            ELSE TRUE
        END AS withdrawn_associates_flag,
        time_type
    FROM {{ ref('stg_workday__store_director_roster_info') }}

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
