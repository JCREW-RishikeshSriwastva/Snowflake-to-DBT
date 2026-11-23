with source as (

    select * from {{ source('loyalty_jc', 'prd_jc_customers_snapshot') }}

),

renamed as (

    select
        snapshot_date as snapshot_date,
        record_created_date as record_created_date,
        loyalty_customer_id as loyalty_customer_id,
        email as email,
        external_customer_id as external_customer_id,
        enrolled_at as enrolled_at,
        status as status,
        top_tier_name as top_tier_name,
        address as address,
        city as city,
        state as state,
        country as country,
        channel as channel,
        brand as brand
    from source

)

select * from renamed
