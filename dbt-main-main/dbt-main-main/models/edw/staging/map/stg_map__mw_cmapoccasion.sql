with source as (

    select * from {{ source('mw_map', 'cmapoccasion') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['brandid','occasionid']) }} AS pk,
        brandid as brand_id,
        occasionid as occasion_id,
        occasion

    from source

)

select * from renamed