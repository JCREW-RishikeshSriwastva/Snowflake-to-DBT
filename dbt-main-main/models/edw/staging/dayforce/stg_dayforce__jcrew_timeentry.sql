{{
    config(
        materialized='incremental',
        unique_key='time_entry_key',
        incremental_strategy='merge',
        on_schema_change='sync_all_columns',
    )
}}

-- Incremental exception to the staging-view default: inbound is a trailing
-- 30-day rolling CSV (Jcrew_TimeEntryExport_YYYYMMDD.csv). Each punch is
-- copied ~30 times. Watermark on the YYYYMMDD in the filename — not the
-- full `_file` path — because the prefix can be archive vs live
-- (/jcrew/Export/PunchExport/archive/...). QUALIFY last-wins in the batch,
-- MERGE new or changed time_entry_key rows. Aged-out punches are never deleted.

{% set has_source_file_date = true %}
{% set has_fivetran_deleted = false %}
{% if execute %}
    {% set source_col_names = adapter.get_columns_in_relation(source('dayforce', 'jcrew_timeentry'))
        | map(attribute='name') | map('upper') | list %}
    {% set has_fivetran_deleted = '_FIVETRAN_DELETED' in source_col_names %}
    {% set existing_relation = adapter.get_relation(this.database, this.schema, this.identifier) %}
    {% if existing_relation %}
        {% set existing_col_names = adapter.get_columns_in_relation(existing_relation)
            | map(attribute='name') | map('upper') | list %}
        {% set has_source_file_date = 'SOURCE_FILE_DATE' in existing_col_names %}
        {# CI reuses the PR schema. A prior view, or a table missing the merge
           key / watermark column, cannot incrementally merge — rebuild once. #}
        {% if existing_relation.is_view
            or 'TIME_ENTRY_KEY' not in existing_col_names
            or not has_source_file_date %}
            {{ config(full_refresh=true) }}
        {% endif %}
    {% endif %}
{% endif %}

{% set export_file_date %}
TRY_TO_DATE(
    REGEXP_SUBSTR(_file, 'Jcrew_TimeEntryExport_([0-9]{8})\\.csv', 1, 1, 'ie', 1),
    'YYYYMMDD'
)
{% endset %}

WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('dayforce', 'jcrew_timeentry')) }}
    FROM {{ source('dayforce', 'jcrew_timeentry') }}
    {% if is_incremental() and has_source_file_date %}
        WHERE {{ export_file_date }} > (SELECT MAX(source_file_date) FROM {{ this }})
    {% endif %}

),

renamed AS (

    SELECT
        -- grain: store + punch start/end date+time + period type + employee
        -- TRIM: Dayforce pads some retail plants (837-846) with a trailing space
        TRIM(org_code) AS store_number,
        TRY_TO_DATE(NULLIF(TRIM(punch_timestart_date::VARCHAR), '00000000'), 'YYYYMMDD') AS punch_start_date,
        TRY_TO_TIME(punch_timestart_time::VARCHAR, 'HH24MISS') AS punch_start_time,
        TRY_TO_DATE(NULLIF(TRIM(punch_timeend_date::VARCHAR), '00000000'), 'YYYYMMDD') AS punch_end_date,
        TRY_TO_TIME(punch_timeend_time::VARCHAR, 'HH24MISS') AS punch_end_time,
        punch_shifttype AS period_type,
        LPAD(TRIM(employee_number), 8, '0') AS employee_number,

        LEFT(TRIM(employee_first_name), 30) AS employee_first_name,
        LEFT(TRIM(employee_last_name), 30) AS employee_last_name,
        TRY_TO_DATE(NULLIF(TRIM(hire_date::VARCHAR), '00000000'), 'YYYYMMDD') AS hire_date,
        TRY_TO_DATE(NULLIF(TRIM(seniority_date::VARCHAR), '00000000'), 'YYYYMMDD') AS seniority_date,

        org_name,
        org_code_desc AS org_code_detail,

        position_clockcode AS position_clock_code,
        position_deptname AS position_department,
        position_deptxref AS position_dept_reference,
        position_jobrank AS position_job_rank,
        position_jobname AS position_job_name,
        position_jobxref AS position_job_reference,
        position_name,
        TRY_TO_BOOLEAN(TRIM(position_isnonservice)) AS is_non_service_position,

        punch_hash,
        sched_hash AS schedule_hash,
        sched_mbhash AS schedule_meal_hash,
        -- 14-char period stamps assumed YYYYMMDDHH24MISS; TRY_ yields null if not
        TRY_TO_TIMESTAMP_NTZ(LPAD(punch_periodstart::VARCHAR, 14, '0'), 'YYYYMMDDHH24MISS') AS punch_period_start_ts,
        TRY_TO_TIMESTAMP_NTZ(LPAD(punch_periodend::VARCHAR, 14, '0'), 'YYYYMMDDHH24MISS') AS punch_period_end_ts,
        -- source holds a date in the last 8 chars despite the timestamp name
        TRY_TO_DATE(RIGHT(LPAD(transaction_timestamp::VARCHAR, 14, '0'), 8), 'YYYYMMDD') AS transaction_time,
        store_docket,

        pcode_name AS pay_code_name,
        pcode_xref AS punch_cross_reference,
        paygroup_name AS pay_group,
        paygroup_xref AS pay_group_reference,
        pay_type_name,
        pay_type_xref AS pay_type_reference,
        TRY_TO_DATE(NULLIF(TRIM(paygroup_periodstart::VARCHAR), '00000000'), 'YYYYMMDD') AS pay_period_start_date,
        TRY_TO_DATE(NULLIF(TRIM(paygroup_periodend::VARCHAR), '00000000'), 'YYYYMMDD') AS pay_period_end_date,

        -- inbound hours are FLOAT; Snowflake TRY_CAST/TRY_TO_NUMBER cannot
        -- convert FLOAT to NUMBER, but CAST can
        punch_labourmetrichours::NUMBER(20, 8) AS labour_metric_hours,
        COALESCE(punch_nethours::NUMBER(20, 8), 0) AS net_hours,

        {{ export_file_date }} AS source_file_date,
        _file AS source_file,
        _fivetran_synced AS last_synced_at,
        -- unexpected in this rolling-CSV load; kept for debugging when present
        {% if has_fivetran_deleted %}_fivetran_deleted{% else %}CAST(NULL AS BOOLEAN){% endif %} AS is_deleted
    FROM source
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY
            store_number,
            punch_start_date,
            punch_start_time,
            punch_end_date,
            punch_end_time,
            period_type,
            employee_number
        ORDER BY source_file_date DESC NULLS LAST, last_synced_at DESC NULLS LAST, punch_hash DESC NULLS LAST
    ) = 1

),

keyed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'store_number',
            'punch_start_date',
            'punch_start_time',
            'punch_end_date',
            'punch_end_time',
            'period_type',
            'employee_number'
        ]) }} AS time_entry_key,
        *
    FROM renamed

),

-- Merge new keys and keys whose punch payload changed (ADR-0007).
-- Identical rolling-window copies are skipped. The export-date watermark
-- still advances on any day that contains first-seen punches (D+1); a later
-- file unsticks a no-change day.
to_merge AS (

    SELECT keyed.*
    FROM keyed
    {% if is_incremental() %}
        LEFT JOIN {{ this }} AS existing
            ON existing.time_entry_key = keyed.time_entry_key
        WHERE existing.time_entry_key IS NULL
            OR existing.punch_hash IS DISTINCT FROM keyed.punch_hash
            OR existing.net_hours IS DISTINCT FROM keyed.net_hours
            OR existing.labour_metric_hours IS DISTINCT FROM keyed.labour_metric_hours
            OR existing.pay_code_name IS DISTINCT FROM keyed.pay_code_name
            OR existing.punch_cross_reference IS DISTINCT FROM keyed.punch_cross_reference
    {% endif %}

)

SELECT * FROM to_merge
