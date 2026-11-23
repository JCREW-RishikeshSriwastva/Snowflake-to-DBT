with source as (

    select * from {{ source('map', 'cmapcolorfamilymapping') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['ColorFamilyLettering']) }} AS pk,
        ColorFamilyLettering as color_family_lettering,
        colorfamily as color_family
    from source

)

select * from renamed
