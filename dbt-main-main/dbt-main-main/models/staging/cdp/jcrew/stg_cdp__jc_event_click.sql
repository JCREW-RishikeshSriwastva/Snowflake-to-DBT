{{
    config(
        unique_key='event_id',
        materialized='view',
        snowflake_warehouse='DBT_M_WH',
        snowflake_warehouse_size='MEDIUM'
    )
}}

WITH
stg_cdp__jc_clicks AS (
    SELECT *
    FROM {{ source('src_cdp_raw', 'jc_clicks') }}
    QUALIFY
        ROW_NUMBER() OVER (PARTITION BY
            clientid, sendid, subscriberkey, emailaddress, subscriberid, listid,
            eventdate, eventtype, sendurlid, urlid, url, alias, batchid, triggeredsendexternalkey, file_name
        ORDER BY ingested_datetime DESC) = 1
),

jc_click_prep AS (
    SELECT
        'emailClick' AS event_type,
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
            'sendurlid',
            'urlid',
            'url',
            'alias',
            'batchid',
            'triggeredsendexternalkey',
            'file_name']) }}
            AS event_id
    FROM
        stg_cdp__jc_clicks
)

SELECT *
FROM jc_click_prep
