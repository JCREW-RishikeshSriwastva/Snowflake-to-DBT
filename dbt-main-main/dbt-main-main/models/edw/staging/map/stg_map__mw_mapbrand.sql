with source as (

    select * from {{ source('mw_map', 'mapbrand') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['brandid']) }} AS pk,
        brandid as brand_id,
        brandname as brand_name
    from source

)

select * from renamed