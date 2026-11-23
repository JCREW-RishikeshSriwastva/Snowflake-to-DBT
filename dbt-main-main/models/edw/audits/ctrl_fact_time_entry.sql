/*
    Control Report: Dayforce time entry

    Purpose: Compare legacy passthrough mart t_dayforce (EDW.ANALYTICS.T_DAYFORCE)
    with new fact_associate_time_entry.

    Grain / primary key (corrected mapping):

      New (fact_associate_time_entry)    Old (t_dayforce)    Format fix
      STORE_NUMBER             PLANT               TRIM (trailing spaces on 837-846)
      EMPLOYEE_NUMBER          RT_SALESNO          none (both 8-digit)
      PERIOD_TYPE              ZPCH_SFT            none
      PUNCH_START_DATE         ZPCH_DST / CALDAY   remove dashes; calday is the same punch start date
      PUNCH_START_TIME         ZPCH_TST            remove colons, left 6
      PUNCH_END_DATE           ZPCH_DED            remove dashes
      PUNCH_END_TIME           ZPCH_TED            remove colons, left 6

    Window: last 30 calendar days. Dayforce inbound is a trailing 30-day rolling
    CSV; stg_edw__t_dayforce also limits to 30 days in dev. Older BW history is
    out of scope until a backfill is agreed.

    Open punches: new null clock-out vs BW 00000000 / 000000 are coalesced to
    those sentinels after the format fix so grain still matches.

    Excluded from comparison (intentional / non-parity):
      - non-retail Dayforce org codes (Corp, Outbound, Care, Inbound, Support,
        and any other non-numeric plant): BW T_DAYFORCE never loaded these.
        New pipeline coverage is documented, not a regression. Filter is
        TRY_TO_NUMBER(TRIM(store_number)) IS NOT NULL.
      - transaction_time / ztrn_time: export-file metadata, not business data
      - time_entry_key / location_key: new surrogate keys not present in legacy
      - hire_date, seniority_date, org/position/pay attributes, hours, store
        attributes: not on the active t_dayforce select list
      - updated_at: system-generated on the new mart

    To get detailed rows that are not aligned, take the Snowflake query generated
    from this model and replace: select * from final
          with: select * from all_records where in_a = false or in_b = false order by 1
*/

{% set old_t_dayforce %}

SELECT
    TRIM(plant) AS store_number,
    rt_salesno AS employee_number,
    zpch_sft AS period_type,
    REPLACE(TO_VARCHAR(zpch_dst), '-', '') AS punch_start_date,
    LEFT(REPLACE(TO_VARCHAR(zpch_tst), ':', ''), 6) AS punch_start_time,
    COALESCE(NULLIF(REPLACE(TO_VARCHAR(zpch_ded), '-', ''), ''), '00000000') AS punch_end_date,
    COALESCE(NULLIF(LEFT(REPLACE(TO_VARCHAR(zpch_ted), ':', ''), 6), ''), '000000') AS punch_end_time,
    TRIM(COALESCE(zefname, '')) AS employee_first_name,
    TRIM(COALESCE(zelname, '')) AS employee_last_name,
    COALESCE(TRIM(zpcd_xrf::VARCHAR), '') AS punch_cross_reference,
    COALESCE(TRIM(zsch_hsh::VARCHAR), '') AS schedule_hash,
    COALESCE(TRIM(zsch_mhsh::VARCHAR), '') AS schedule_meal_hash,
    COALESCE(TRIM(zpch_hsh::VARCHAR), '') AS punch_hash
FROM {{ ref('t_dayforce') }}
WHERE TO_DATE(calday, 'YYYYMMDD') >= DATEADD('day', -30, CURRENT_DATE())
    AND TRY_TO_NUMBER(TRIM(plant)) IS NOT NULL
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
        TRIM(plant),
        rt_salesno,
        zpch_sft,
        REPLACE(TO_VARCHAR(zpch_dst), '-', ''),
        LEFT(REPLACE(TO_VARCHAR(zpch_tst), ':', ''), 6),
        COALESCE(NULLIF(REPLACE(TO_VARCHAR(zpch_ded), '-', ''), ''), '00000000'),
        COALESCE(NULLIF(LEFT(REPLACE(TO_VARCHAR(zpch_ted), ':', ''), 6), ''), '000000')
    ORDER BY ztrn_time DESC NULLS LAST, zpch_hsh DESC NULLS LAST
) = 1

{% endset %}


{% set new_fact_associate_time_entry %}

SELECT
    TRIM(store_number) AS store_number,
    employee_number,
    period_type,
    REPLACE(TO_VARCHAR(punch_start_date), '-', '') AS punch_start_date,
    LEFT(REPLACE(TO_VARCHAR(punch_start_time), ':', ''), 6) AS punch_start_time,
    COALESCE(NULLIF(REPLACE(TO_VARCHAR(punch_end_date), '-', ''), ''), '00000000') AS punch_end_date,
    COALESCE(NULLIF(LEFT(REPLACE(TO_VARCHAR(punch_end_time), ':', ''), 6), ''), '000000') AS punch_end_time,
    TRIM(COALESCE(employee_first_name, '')) AS employee_first_name,
    TRIM(COALESCE(employee_last_name, '')) AS employee_last_name,
    COALESCE(TRIM(punch_cross_reference), '') AS punch_cross_reference,
    COALESCE(TRIM(schedule_hash), '') AS schedule_hash,
    COALESCE(TRIM(schedule_meal_hash), '') AS schedule_meal_hash,
    COALESCE(TRIM(punch_hash), '') AS punch_hash
FROM {{ ref('fact_associate_time_entry') }}
WHERE punch_start_date >= DATEADD('day', -30, CURRENT_DATE())
    AND TRY_TO_NUMBER(TRIM(store_number)) IS NOT NULL

{% endset %}


{{
    audit_helper.compare_queries(
        a_query     = old_t_dayforce,
        b_query     = new_fact_associate_time_entry,
        primary_key = [
            'store_number',
            'employee_number',
            'period_type',
            'punch_start_date',
            'punch_start_time',
            'punch_end_date',
            'punch_end_time'
        ],
        summarize   = true
    )
}}
