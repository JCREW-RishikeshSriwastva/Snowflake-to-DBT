with source as (

    select * from {{ source('map', 'cmapconstruction') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['constructionid']) }} AS pk,
        constructionid as construction_id,
        construction as construction
    from source

)

select * from renamed
