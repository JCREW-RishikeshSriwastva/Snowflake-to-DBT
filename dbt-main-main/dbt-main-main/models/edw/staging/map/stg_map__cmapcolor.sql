with source as (

    select * from {{ source('map', 'cmapcolor') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['colorid']) }} AS pk,
        colorid as color_id,
        colorkey as color_key,
        colorname as color_name,
        colorfamilyid as color_family_id,
        colorfamily as color_family
    from source

)

select * from renamed
