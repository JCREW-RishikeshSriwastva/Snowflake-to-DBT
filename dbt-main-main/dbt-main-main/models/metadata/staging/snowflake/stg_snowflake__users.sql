WITH source AS (
    SELECT * FROM {{ source('snowflake_account_usage', 'users') }}
),

final AS (
    SELECT
        user_id,
        name AS user_name,
        login_name,
        email,
        type AS user_type,
        CAST(disabled AS BOOLEAN) AS is_disabled,
        created_on,
        deleted_on,
        last_success_login,
        DATE(last_success_login) AS user_account_last_accessed_on,
        deleted_on IS NOT NULL AS is_deleted
    FROM source
)

SELECT * FROM final
