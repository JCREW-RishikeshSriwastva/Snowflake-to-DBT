with 

source as (

    select * from {{ source('src_sharepoint__store_ops', 'event_tracker') }}

),

renamed as (

    select
        store_number,
        event_date::date as event_date,
        event_sales,
        event_type,
        appointment_type,
        appointment_date::date as appointment_date,
        appointment_sales,
        recap_type

    from source

)

select * from renamed
