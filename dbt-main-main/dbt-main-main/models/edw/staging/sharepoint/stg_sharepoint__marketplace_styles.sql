with source as (

    select *
    from {{ source('src_sharepoint_mpa', 'marketplace_styles') }}

),

renamed as (

    select
        trim(style_id) as style_id,
        nullif(trim(label), '') as label
    from source

)

select * from renamed
