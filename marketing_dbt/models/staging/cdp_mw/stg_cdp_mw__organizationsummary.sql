with source as (

    select * from {{ source('cdp_mw', 'organizationsummary') }}

),

renamed as (

    select
        id as id,
        level1code as level1code,
        level1name as level1name,
        level2name as level2name,
        level3name as level3name,
        level4name as level4name,
        level5name as level5name,
        type as type,
        city as city,
        zip as zip,
        state as state,
        country as country,
        status as status,
        subtype as subtype,
        c_brand as c_brand,
        c_storeopendate as c_storeopendate
    from source

)

select * from renamed
