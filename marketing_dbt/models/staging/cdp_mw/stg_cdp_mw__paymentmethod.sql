with source as (

    select * from {{ source('cdp_mw', 'paymentmethod') }}

),

renamed as (

    select
        id as id,
        name as name,
        description as description,
        type as type,
        subtype as subtype,
        source as source
    from source

)

select * from renamed
