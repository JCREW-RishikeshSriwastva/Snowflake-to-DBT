with source as (

    select * from {{ source('cdp_mw', 'transactionpaymentmethodxref') }}

),

renamed as (

    select
        id as id,
        paymentmethodid as paymentmethodid,
        transactionid as transactionid,
        salerevenue as salerevenue,
        transactiontimestamp as transactiontimestamp,
        source as source
    from source

)

select * from renamed
