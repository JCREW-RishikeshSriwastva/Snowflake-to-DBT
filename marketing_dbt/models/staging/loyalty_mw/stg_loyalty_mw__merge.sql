with source as (

    select * from {{ source('loyalty_mw', 'prd_mw_merge') }}

),

renamed as (

    select
        record_created_date as record_created_date,
        victim_loyalty_customer_id as victim_loyalty_customer_id
    from source

)

select * from renamed
