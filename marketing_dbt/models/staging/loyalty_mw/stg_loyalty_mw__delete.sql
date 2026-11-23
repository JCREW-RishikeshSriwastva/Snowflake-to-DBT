with source as (

    select * from {{ source('loyalty_mw', 'prd_mw_delete') }}

),

renamed as (

    select
        record_created_date as record_created_date,
        loyalty_customer_id as loyalty_customer_id
    from source

)

select * from renamed
