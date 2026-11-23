-- Isolate punch-to-store joins and punch-vs-hours grain handling.
-- Ephemeral by folder default; fact_associate_time_entry materializes the result.
-- Hours extract (stg_dayforce__employee_hours) is TBC — regular/OT hours, pay_rate,
-- commission_amount, bonus_amount, and USD conversion join here once that staging
-- model exists and the employee+day+store grain is confirmed. Employee master nav
-- attributes (employee_store, employee_job_code, employee_status) stay off until
-- the HR source is identified.

WITH punches AS (

    SELECT
        time_entry_key,
        store_number,
        punch_start_date,
        punch_start_time,
        punch_end_date,
        punch_end_time,
        period_type,
        employee_number,
        employee_first_name,
        employee_last_name,
        hire_date,
        seniority_date,
        org_name,
        org_code_detail,
        position_clock_code,
        position_department,
        position_dept_reference,
        position_job_rank,
        position_job_name,
        position_job_reference,
        position_name,
        is_non_service_position,
        punch_hash,
        schedule_hash,
        schedule_meal_hash,
        punch_period_start_ts,
        punch_period_end_ts,
        transaction_time,
        store_docket,
        pay_code_name,
        punch_cross_reference,
        pay_group,
        pay_group_reference,
        pay_type_name,
        pay_type_reference,
        pay_period_start_date,
        pay_period_end_date,
        labour_metric_hours,
        net_hours
    FROM {{ ref('stg_dayforce__jcrew_timeentry') }}

),

store_attr AS (

    SELECT
        store_number,
        location_key,
        store_category,
        sales_org AS sales_organization,
        comp_code AS company_code,
        distribution_channel
    FROM {{ ref('store') }}

),

joined AS (

    SELECT
        p.time_entry_key,
        s.location_key,
        TRIM(p.store_number) AS store_number,
        p.punch_start_date,
        p.punch_start_time,
        p.punch_end_date,
        p.punch_end_time,
        p.period_type,
        p.employee_number,
        p.employee_first_name,
        p.employee_last_name,
        p.hire_date,
        p.seniority_date,
        p.org_name,
        p.org_code_detail,
        p.position_clock_code,
        p.position_department,
        p.position_dept_reference,
        p.position_job_rank,
        p.position_job_name,
        p.position_job_reference,
        p.position_name,
        p.is_non_service_position,
        p.punch_hash,
        p.schedule_hash,
        p.schedule_meal_hash,
        p.punch_period_start_ts,
        p.punch_period_end_ts,
        p.transaction_time,
        p.store_docket,
        p.pay_code_name,
        p.punch_cross_reference,
        p.pay_group,
        p.pay_group_reference,
        p.pay_type_name,
        p.pay_type_reference,
        p.pay_period_start_date,
        p.pay_period_end_date,
        p.labour_metric_hours,
        p.net_hours,
        s.store_category,
        s.sales_organization,
        s.company_code,
        s.distribution_channel
    FROM punches AS p
    LEFT JOIN store_attr AS s
        ON LTRIM(TRIM(p.store_number), '0') = s.store_number

)

SELECT * FROM joined
