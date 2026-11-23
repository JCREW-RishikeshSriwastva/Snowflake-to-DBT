with source as (

    select * from {{ source('map', 'cmapdetail') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['detailid']) }} AS pk,
        detailid as detail_id,
        detail as detail
    from source

)

select * from renamed
