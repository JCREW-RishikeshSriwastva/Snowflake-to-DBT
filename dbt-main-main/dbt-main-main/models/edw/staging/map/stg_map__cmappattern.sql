with source as (

    select * from {{ source('map', 'cmappattern') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['patternid']) }} AS pk,
        patternid as pattern_id,
        pattern

    from source

)

select * from renamed
