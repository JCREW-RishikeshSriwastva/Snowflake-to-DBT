{{
    config(severity='error')
}}

/*
    Asserts that every inbound Dayforce TimeEntry `_file` matches
    Jcrew_TimeEntryExport_YYYYMMDD.csv (the token staging parses for the
    incremental watermark).

    Staging uses TRY_TO_DATE(REGEXP_SUBSTR(_file, ...), 'YYYYMMDD') as
    source_file_date. A changed filename yields NULL, and
    WHERE NULL > MAX(source_file_date) skips the file with no alert.

    If this test fails:
      1. Inspect the returned `_file` values for the new naming convention.
      2. Update the regex in the `export_file_date` jinja set of
         stg_dayforce__jcrew_timeentry.sql, then this test, to match.
*/

SELECT DISTINCT _file
FROM {{ source('dayforce', 'jcrew_timeentry') }}
WHERE TRY_TO_DATE(
    REGEXP_SUBSTR(_file, 'Jcrew_TimeEntryExport_([0-9]{8})\\.csv', 1, 1, 'ie', 1),
    'YYYYMMDD'
) IS NULL
