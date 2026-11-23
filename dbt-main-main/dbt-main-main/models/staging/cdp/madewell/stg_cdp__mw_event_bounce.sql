{{
    config(
        unique_key='event_id',
        materialized='view',
        snowflake_warehouse='DBT_M_WH',
        snowflake_warehouse_size='MEDIUM'
    )
}}

WITH
bounce AS (
    SELECT *
    FROM {{ source('src_cdp_raw', 'mw_bounces') }}
    QUALIFY
        ROW_NUMBER() OVER (PARTITION BY
            clientid, sendid, subscriberkey, emailaddress, subscriberid, listid,
            eventdate, eventtype, bouncecategory, smtpcode, bouncereason, batchid, triggeredsendexternalkey, file_name
        ORDER BY ingested_datetime DESC) = 1
),

bounce_prep AS (
    SELECT
        'emailBounce' AS event_type,
        bouncecategory AS subtype,
        subscriberkey AS customer_id,
        emailaddress AS email,
        listid AS source_list_number,
        sendid AS source_message_number,
        'MW' AS brand_id,
        bouncereason AS reason,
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
            'bouncecategory',
            'smtpcode',
            'bouncereason',
            'batchid',
            'triggeredsendexternalkey',
            'file_name']) }} AS event_id
    FROM
        bounce
)

SELECT * FROM bounce_prep