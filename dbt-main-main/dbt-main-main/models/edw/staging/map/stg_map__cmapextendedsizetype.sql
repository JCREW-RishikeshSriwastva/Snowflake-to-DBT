with source as (

    select * from {{ source('map', 'cmapextendedsizetype') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['extendedsizetypeid']) }} AS pk,
        extendedsizetypeid as extended_size_type_id,
        extendedsizetype as extended_size_type

    from source

)

select * from renamed
