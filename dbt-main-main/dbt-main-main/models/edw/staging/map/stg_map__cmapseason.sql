with source as (

    select * from {{ source('map', 'cmapseason') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['seasonid']) }} AS pk,
        seasonid as season_id,
        seasonname as season_name

    from source

)

select * from renamed
