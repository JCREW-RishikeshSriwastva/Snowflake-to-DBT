with source as (

    select *
    from {{ source('src_sharepoint_mpa', 'price_position') }}

),

renamed as (

    select
        nullif(trim(class_id), '') as class_id,
        good_min,
        good_max,
        better_min,
        better_max,
        best_min,
        best_max
    from source

)

select * from renamed
