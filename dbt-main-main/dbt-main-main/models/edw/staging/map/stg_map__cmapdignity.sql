with source as (

    select * from {{ source('map', 'cmapdignity') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['dignityid']) }} AS pk,
        dignityid as dignity_id,
        dignity as dignity
    from source

)

select * from renamed
