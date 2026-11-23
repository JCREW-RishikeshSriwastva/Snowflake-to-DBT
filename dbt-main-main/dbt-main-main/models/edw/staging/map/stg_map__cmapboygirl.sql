with source as (

    select * from {{ source('map', 'cmapboygirl') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['boygirlid']) }} AS pk,
        boygirlid as boy_girl_id,
        boygirl as boy_girl
    from source

)

select * from renamed
