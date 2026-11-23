with source as (

    select * from {{ source('edwprd_rpt', 'location') }}

),

renamed as (

    select
        "Location Key" as location_key,
        "Location Nat Key" as location_nat_key,
        "Brand" as brand,
        "Brand ID" as brand_id,
        "Channel Flag" as channel_flag,
        "Distribution Channel" as distribution_channel,
        "Region" as region,
        "Sub Region" as sub_region,
        "District" as district,
        "Store Number" as store_number,
        "Store" as store,
        "Store Type ID" as store_type_id,
        "Store Opened Date" as store_opened_date,
        "Store Comp Indicator" as store_comp_indicator,
        "Store Closed Date" as store_closed_date,
        "Store Opened Year" as store_opened_year,
        "Store Location" as store_location,
        "Store Concept" as store_concept,
        "Store Type" as store_type,
        "Brand Sort" as brand_sort,
        "Plus" as plus
    from source

)

select * from renamed
