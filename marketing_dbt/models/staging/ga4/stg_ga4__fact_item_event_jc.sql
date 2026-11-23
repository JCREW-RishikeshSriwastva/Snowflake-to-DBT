with source as (

    select * from {{ source('ga4', 'fact_item_event_jc') }}

),

renamed as (

    select
        event_key as event_key,
        session_key as session_key,
        event_name as event_name,
        event_date as event_date,
        material_id as material_id,
        style_id as style_id,
        is_app as is_app,
        is_add_to_cart as is_add_to_cart,
        is_pdp_view as is_pdp_view,
        is_add_to_favorite as is_add_to_favorite,
        updated_at as updated_at
    from source

)

select * from renamed
