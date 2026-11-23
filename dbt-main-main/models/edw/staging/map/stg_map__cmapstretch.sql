with source as (

    select * from {{ source('map', 'cmapstretch') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['stretchid']) }} AS pk,
        stretchid as stretch_id,
        stretch

    from source

)

select * from renamed
