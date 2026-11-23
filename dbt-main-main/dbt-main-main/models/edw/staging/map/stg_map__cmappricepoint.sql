with source as (

    select * from {{ source('map', 'cmappricepoint') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['pricepointid']) }} AS pk,
        pricepointid as price_point_id,
        pricepoint as price_point

    from source

)

select * from renamed
