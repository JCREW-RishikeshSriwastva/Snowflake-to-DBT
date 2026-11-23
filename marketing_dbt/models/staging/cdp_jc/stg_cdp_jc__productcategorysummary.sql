with source as (

    select * from {{ source('cdp_jc', 'productcategorysummary') }}

),

renamed as (

    select
        id as id,
        level1code as level1code,
        level1name as level1name,
        level2name as level2name,
        level3name as level3name,
        level4name as level4name,
        level5name as level5name,
        url as url,
        imageurl as imageurl
    from source

)

select * from renamed
