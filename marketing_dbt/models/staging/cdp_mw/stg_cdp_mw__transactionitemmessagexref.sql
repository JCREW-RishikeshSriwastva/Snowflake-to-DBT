with source as (

    select * from {{ source('cdp_mw', 'transactionitemmessagexref') }}

),

renamed as (

    select
        id as id,
        messageid as messageid,
        sourcetransactionitemnumber as sourcetransactionitemnumber,
        type as type,
        source as source
    from source

)

select * from renamed
