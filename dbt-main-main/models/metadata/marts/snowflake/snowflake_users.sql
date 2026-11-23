WITH raw AS (
    SELECT
        user_id,
        user_name,
        user_type,
        login_name,
        email,
        is_deleted,
        is_disabled,
        created_on,
        deleted_on,
        user_account_last_accessed_on
    FROM {{ ref('stg_snowflake__users') }}
)

SELECT
    user_id,
    user_name,
    login_name,
    user_type,
    email,
    is_disabled,
    is_deleted,
    created_on,
    deleted_on,
    user_account_last_accessed_on
FROM raw
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY user_name
        ORDER BY is_deleted ASC, created_on DESC
    ) = 1