with source as (

    select * from {{ source('map', 'cmapcolorfamily') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['cmapcolorfamilyid']) }} AS pk,
        cmapcolorfamilyid as cmap_color_family_id,
        colorfamily as color_family
    from source

)

select * from renamed
