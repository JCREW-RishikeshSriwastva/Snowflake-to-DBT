with source as (

    select * from {{ source('map', 'cmapcolorhue') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['colorhueid']) }} AS pk,
        colorhueid as color_hue_id,
        colorhue as color_hue
    from source

)

select * from renamed
