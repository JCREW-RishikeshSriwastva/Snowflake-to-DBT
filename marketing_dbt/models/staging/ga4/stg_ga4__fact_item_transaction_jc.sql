with source as (

    select * from {{ source('ga4', 'fact_item_transaction_jc') }}

),

renamed as (

    select
        transaction_id as transaction_id,
        event_key as event_key,
        session_key as session_key,
        material_id as material_id,
        style_id as style_id,
        event_date as event_date,
        quantity as quantity,
        revenue as revenue,
        unit_cost as unit_cost,
        is_missing_in_cdp as is_missing_in_cdp,
        updated_at as updated_at
    from source

)

select * from renamed
