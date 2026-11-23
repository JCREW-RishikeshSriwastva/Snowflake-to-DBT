with source as (

    select * from {{ source('cdp_mw', 'productsummary') }}

),

renamed as (

    select
        id as id,
        firsttransactiondate as firsttransactiondate,
        lasttransactiondate as lasttransactiondate,
        name as name,
        description as description,
        imageurl as imageurl,
        parentproductid as parentproductid,
        status as status,
        brandname as brandname,
        color as color,
        c_colordescription as c_colordescription,
        c_silhouette as c_silhouette,
        c_pattern as c_pattern,
        c_customer as c_customer,
        c_label as c_label,
        c_construction as c_construction,
        c_seasoncd as c_seasoncd,
        c_season as c_season,
        c_seasonyear as c_seasonyear,
        c_occasion as c_occasion,
        c_sustainability as c_sustainability,
        c_priceposition as c_priceposition,
        c_merchfit as c_merchfit,
        c_marketplaceflag as c_marketplaceflag
    from source

)

select * from renamed
