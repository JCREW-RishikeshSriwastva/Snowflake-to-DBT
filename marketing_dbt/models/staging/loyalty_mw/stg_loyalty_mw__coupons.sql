with source as (

    select * from {{ source('loyalty_mw', 'prd_mw_coupons') }}

),

renamed as (

    select
        record_created_date as record_created_date,
        loyalty_coupon_id as loyalty_coupon_id,
        code as code,
        updated_at as updated_at,
        loyalty_customer_id as loyalty_customer_id,
        email as email,
        external_customer_id as external_customer_id,
        status as status,
        redeemed_at as redeemed_at,
        expires_at as expires_at,
        used_at as used_at,
        pos_code as pos_code
    from source

)

select * from renamed
