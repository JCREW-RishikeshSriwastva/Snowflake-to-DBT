with source as (

    select * from {{ source('map', 'merplmstaging') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['plmstagingid']) }} AS pk,
        plmstagingid as plm_staging_id,
        productdescription as product_description,
        colorwaydescription as colorway_description
    from source

)

select * from renamed
