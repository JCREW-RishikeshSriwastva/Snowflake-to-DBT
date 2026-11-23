with source as (

    select * from {{ source('cdp_jc', 'productcategoryxref') }}

),

renamed as (

    select
        id as id,
        productid as productid,
        productcategoryid as productcategoryid,
        source as source
    from source

)

select * from renamed
