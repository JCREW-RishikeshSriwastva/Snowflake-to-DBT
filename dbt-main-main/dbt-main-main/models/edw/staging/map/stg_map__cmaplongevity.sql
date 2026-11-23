with source as (

    select * from {{ source('map', 'cmaplongevity') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['longevityid']) }} AS pk,
        longevityid as longevity_id,
        longevity as longevity
    from source

)

select * from renamed
