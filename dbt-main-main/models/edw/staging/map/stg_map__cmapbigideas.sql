with source as (

    select * from {{ source('map', 'cmapbigideas') }}

),

renamed as (

    select
    {{ dbt_utils.generate_surrogate_key(['bigideaid','brandid','periodid']) }} AS pk,
        bigideaid as big_idea_id,
        brandid as brand_id,
        periodid as period_id,
        bigidea as big_idea

    from source

)

select * from renamed
