WITH tables AS (
    SELECT * FROM {{ ref('stg_snowflake__tables') }}
)

SELECT * FROM tables
WHERE is_current = TRUE