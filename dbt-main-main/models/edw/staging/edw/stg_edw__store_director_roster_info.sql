/*
    Staging for legacy EDW.ANALYTICS.STORE_DIRECTOR_ROSTER_INFO.

    Used by ctrl_store_associates to reconstruct the pre-DA-4744
    store_associates pipeline. DATE() matches the old staging cast;
    the current Workday staging uses TRY_TO_DATE instead.
*/

SELECT
    employee_id,
    first_name,
    last_name,
    store_number,
    job_profile,
    email_primary_work,
    employee_status,
    DATE(terminate_date, 'YYYY-MM-DD') AS terminate_date,
    time_type
FROM {{ source('edw', 'store_director_roster_info') }}
