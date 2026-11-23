with source as (

    select *
    from {{ source('src_sharepoint_mpa', 'brand_collaboration') }}

),

renamed as (

    select
        nullif(trim(style_id), '') as style_id,
        nullif(trim(color_id), '') as color_id,
        nullif(trim(collaboration), '') as collaboration
    from source

)

select * from renamed
