with source as (

    select * from {{ source('map', 'mapstylecolor') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['colorid', 'styleid']) }} AS pk,
        colorid as color_id,
        styleid as style_id,
        boygirlid as boy_girl_id,
        colorhueid as color_hue_id,
        denimwashheelmwgroupid as denim_wash_heel_mw_group_id,
        longevityid as longevity_id,
        storedirectiveid as store_directive_id,
        bigideaid as big_idea_id

    from source

)

select * from renamed
