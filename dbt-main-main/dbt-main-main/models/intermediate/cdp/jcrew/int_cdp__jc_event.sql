{{
    config(
        unique_key='event_id',
        materialized='incremental',
        incremental_strategy='merge',
        snowflake_warehouse='DBT_M_WH',
        snowflake_warehouse_size='MEDIUM'
    )
}}

WITH
stg_cdp__jc_event_sent AS (
    SELECT * FROM {{ ref('stg_cdp__jc_event_sent') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__jc_event_open AS (
    SELECT * FROM {{ ref('stg_cdp__jc_event_open') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__jc_event_not_sent AS (
    SELECT * FROM {{ ref('stg_cdp__jc_event_not_sent') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__jc_event_click AS (
    SELECT * FROM {{ ref('stg_cdp__jc_event_click') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__jc_event_bounce AS (
    SELECT * FROM {{ ref('stg_cdp__jc_event_bounce') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__fa_event_sent AS (
    SELECT * FROM {{ ref('stg_cdp__fa_event_sent') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__fa_event_open AS (
    SELECT * FROM {{ ref('stg_cdp__fa_event_open') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__fa_event_not_sent AS (
    SELECT * FROM {{ ref('stg_cdp__fa_event_not_sent') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__fa_event_click AS (
    SELECT * FROM {{ ref('stg_cdp__fa_event_click') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
),

stg_cdp__fa_event_bounce AS (
    SELECT * FROM {{ ref('stg_cdp__fa_event_bounce') }}
    {% if is_incremental() %}
    WHERE last_updated_datetime > (SELECT MAX(last_updated_datetime) AS max_update FROM {{ this }})
    {% endif %}
)

SELECT * FROM stg_cdp__jc_event_sent
UNION ALL
SELECT * FROM stg_cdp__jc_event_open
UNION ALL
SELECT * FROM stg_cdp__jc_event_not_sent
UNION ALL
SELECT * FROM stg_cdp__jc_event_click
UNION ALL
SELECT * FROM stg_cdp__jc_event_bounce
UNION ALL
SELECT * FROM stg_cdp__fa_event_sent
UNION ALL
SELECT * FROM stg_cdp__fa_event_open
UNION ALL
SELECT * FROM stg_cdp__fa_event_not_sent
UNION ALL
SELECT * FROM stg_cdp__fa_event_click
UNION ALL
SELECT * FROM stg_cdp__fa_event_bounce