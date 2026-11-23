with source as (

    select * from {{ source('map', 'cmaplabel') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['brandid', 'labelid']) }} AS pk,
        brandid as brand_id,
        labelid as label_id,
        label as label
    from source

)

select * from renamed
