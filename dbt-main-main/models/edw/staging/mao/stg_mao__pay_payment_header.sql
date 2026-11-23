-- payment header

with


source as (

     SELECT * FROM {{ source('src_default_payment__mao', 'pay_payment_header') }}


),

renamed as (

    select 

        -- taking all columns for now, until we know what we need, then will trim this down
        
        pk::VARCHAR as payment_header_pk,
        * EXCLUDE (pk,created_timestamp,updated_timestamp,_fivetran_synced),
        
        -- renames
        created_timestamp as created_at_utc,
        updated_timestamp as updated_at_utc,
        _fivetran_synced as _fivetran_synced_utc,


        -- add more fields

        -- est fields for reporting purposes

        convert_timezone('America/New_York',created_timestamp) as created_at,
        convert_timezone('America/New_York',updated_timestamp) as updated_at,
        convert_timezone('America/New_York',_fivetran_synced) as _fivetran_synced

        
        
    from  source

)

select * from renamed