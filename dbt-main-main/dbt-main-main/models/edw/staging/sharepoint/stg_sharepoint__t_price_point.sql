with source as (

    select *
    from {{ source('src_sharepoint_mpa', 't_price_point') }}

),

renamed as (

    select
        nullif(trim(brand_id), '')    as brand_id,
        nullif(trim(price_point), '') as price_point,
        min_price_point,
        max_price_point
    from source
    -- source has duplicate loads of the same SharePoint file (csv and xlsx); keep only
    -- the xlsx load so staging grain stays one row per brand_id + price_point range.
    where upper(_file) = 'MPA/PRICE_POINT.XLSX'

)

select * from renamed
