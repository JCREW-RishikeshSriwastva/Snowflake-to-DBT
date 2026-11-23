with source as (

    select * from {{ source('ga4', 'dim_item_jc') }}

),

renamed as (

    select
        material_id as material_id,
        style_id as style_id,
        division_name as division_name,
        silhouette as silhouette,
        occasion as occasion,
        construction as construction,
        customer as customer,
        pattern as pattern,
        is_missing_in_cdp as is_missing_in_cdp,
        updated_at as updated_at
    from source

)

select * from renamed
