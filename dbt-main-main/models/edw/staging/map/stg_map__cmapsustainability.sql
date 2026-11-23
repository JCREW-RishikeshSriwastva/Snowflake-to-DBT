with source as (

    select * from {{ source('map', 'cmapsustainability') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['sustainabilityid']) }} AS pk,
        sustainabilityid as sustainability_id,
        sustainability,


    from source

)

select * from renamed
