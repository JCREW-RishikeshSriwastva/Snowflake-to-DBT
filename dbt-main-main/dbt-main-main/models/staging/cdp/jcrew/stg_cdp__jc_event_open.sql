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
opens AS (
    SELECT *
    FROM {{ source('src_cdp_raw', 'jc_opens') }}
    {% if is_incremental() %}
        WHERE ingested_datetime > (SELECT MAX(last_updated_datetime) AS last_updated_datetime FROM {{ this }})
    {% endif %}
    QUALIFY
        ROW_NUMBER() OVER (PARTITION BY
            clientid, sendid, subscriberkey, emailaddress, subscriberid, listid,
            eventdate, eventtype, batchid, triggeredsendexternalkey, file_name
        ORDER BY ingested_datetime DESC) = 1
),

open_prep AS (
    SELECT
        'emailOpen' AS event_type,
        NULL AS subtype,
        subscriberkey AS customer_id,
        emailaddress AS email,
        listid AS source_list_number,
        sendid AS source_message_number,
        'JC' AS brand_id,
        NULL AS reason,
        ingested_datetime AS last_updated_datetime,
        TO_TIMESTAMP(eventdate, 'MM/DD/YYYY HH12:MI:SS AM') AS event_timestamp,
        {{ dbt_utils.generate_surrogate_key([
            'clientid',
            'sendid',
            'subscriberkey',
            'emailaddress',
            'subscriberid',
            'listid',
            'eventdate',
            'eventtype',
            'batchid',
            'triggeredsendexternalkey',
            'file_name']) }} AS event_id
    FROM
        opens
)

SELECT * FROM open_prep