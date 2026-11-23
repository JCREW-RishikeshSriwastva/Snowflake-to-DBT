with source as (

    select * from {{ source('loyalty_mw', 'prd_mw_events') }}

),

renamed as (

    select
        record_created_date as record_created_date,
        loyalty_customer_id as loyalty_customer_id,
        email as email,
        external_customer_id as external_customer_id,
        type as type,
        transaction_date as transaction_date,
        expires_at as expires_at,
        value as value,
        points as points,
        status as status,
        channel as channel,
        tier_at_event as tier_at_event,
        order_id as order_id,
        offers_redeemed as offers_redeemed,
        reward_code as reward_code,
        offer_pos_code as offer_pos_code
    from source

)

select * from renamed
