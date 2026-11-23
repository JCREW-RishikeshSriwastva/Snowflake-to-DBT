with source as (

    select *
    from {{ source('src_sharepoint_mpa', 'fashion_pyramid') }}

),

renamed as (

    select
        brand_id,
        season_id,
        fashion_bucket,
        fashion_basic,
        season_halves,
        season_quarters,
        life_weeks
    from source

)

select * from renamed
