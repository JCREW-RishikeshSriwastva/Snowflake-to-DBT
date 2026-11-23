with source as (

    select * from {{ source('cdp_jc', 'address') }}

),

renamed as (

    select
        id as id,
        sourceaddressnumber as sourceaddressnumber,
        city as city,
        zip as zip,
        state as state,
        country as country,
        name as name,
        type as type,
        source as source
    from source

)

select * from renamed
