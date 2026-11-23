-- Source SCD2 of the nightly Workday roster file.
-- Reads stg_workday__store_director_roster_info so the latest-file filter,
-- TRY_TO_DATE casts, and unique employee_id test stay in one place.
-- strategy=check on all staging columns: ingested_date/file_name are not in
-- staging, so identical nightly reloads do not create history.
-- hard_deletes=invalidate closes rows that drop off the latest file.
-- dbt snapshot does not run tests; build/test staging first so a short or
-- duplicate file cannot silently invalidate SCD2 rows.
{% snapshot snapshot_workday__store_director_roster_info %}

{{
    config(
        unique_key='employee_id',
        strategy='check',
        check_cols='all',
        hard_deletes='invalidate'
    )
}}

SELECT * FROM {{ ref('stg_workday__store_director_roster_info') }}

{% endsnapshot %}
