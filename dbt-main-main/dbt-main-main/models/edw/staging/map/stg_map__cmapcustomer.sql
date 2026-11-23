with source as (

    select * from {{ source('map', 'cmapcustomer') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['customerid', 'brandid']) }} AS pk,
        customerid as customer_id,
        brandid as brand_id,
        customer as customer
    from source

)

select * from renamed
