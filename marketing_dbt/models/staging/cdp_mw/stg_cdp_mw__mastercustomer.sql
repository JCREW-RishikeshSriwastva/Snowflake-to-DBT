with source as (

    select * from {{ source('cdp_mw', 'mastercustomer') }}

),

renamed as (

    select
        id as id,
        mastercustomerid as mastercustomerid,
        customerid as customerid
    from source

)

select * from renamed
