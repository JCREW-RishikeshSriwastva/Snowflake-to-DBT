{{
    config(
        materialized = 'view'
    )
}}

WITH hyperion_store_comp AS (
    SELECT
        pk,
        period_day,
        point_of_view,
        update_ts
    FROM
        {{ ref('stg_hyperion__store_comp') }}
    WHERE update_ts = (SELECT MAX(update_ts) FROM {{ ref('stg_hyperion__store_comp') }})
),

unpivoted_data AS (
    SELECT *
    FROM hyperion_store_comp,
        TABLE(SPLIT_TO_TABLE(point_of_view, ','))
),

pivoted_data AS (
    SELECT
        period_day,
        "1" AS fy_yy,
        "3" AS br_store,
        "6" AS flag_description
    FROM
        unpivoted_data PIVOT (MIN(value) FOR index IN (ANY))
),

pivoted_final AS (
    SELECT
        period_day,
        SUBSTR(SPLIT_PART(period_day, '_', 2), 3) AS week_number,
        LOWER(SPLIT_PART(period_day, '_', -1)) AS day_name,
        CAST('20' || SUBSTR(fy_yy, 3) AS INTEGER) AS year_number,
        REGEXP_SUBSTR(SUBSTR(br_store, 4), '\\b\\d{4}\\b', 1, 1) AS store_number,
        flag_description,
        CASE
            WHEN flag_description IN ('CT_COMP_FLAG', 'CT_COMP_FLAG_STORED') THEN TRUE ELSE FALSE
        END AS is_comp_flag
    FROM
        pivoted_data
    WHERE
        LENGTH(REGEXP_SUBSTR(SUBSTR(br_store, 4), '\\b\\d{4}\\b', 1, 1)) > 0
)

SELECT * FROM pivoted_final
