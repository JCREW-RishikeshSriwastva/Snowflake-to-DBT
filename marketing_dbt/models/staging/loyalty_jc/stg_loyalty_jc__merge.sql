with source as (

    select * from {{ source('loyalty_jc', 'prd_jc_merge') }}

),

renamed as (

    select
        record_created_date as record_created_date,
        victim_loyalty_customer_id as victim_loyalty_customer_id
    from source

)

select * from renamed
