with source as (

    select * from {{ source('cdp_mw', 'transactionsummary') }}

),

renamed as (

    select
        id as id,
        mastercustomerid as mastercustomerid,
        mastercustomertransactionsequence as mastercustomertransactionsequence,
        transactiontimestampfk as transactiontimestampfk,
        sourcetransactionitemnumber as sourcetransactionitemnumber,
        transactionid as transactionid,
        organizationid as organizationid,
        productid as productid,
        type as type,
        subtype as subtype,
        quantity as quantity,
        salerevenue as salerevenue,
        discount as discount,
        costbasis as costbasis,
        tax as tax,
        shippingrevenue as shippingrevenue,
        shippingcost as shippingcost,
        otherrevenue as otherrevenue,
        othercost as othercost,
        customerid as customerid,
        transactiondate as transactiondate,
        sourceemployeenumber as sourceemployeenumber,
        transactiontimestamp as transactiontimestamp,
        c_brand as c_brand,
        c_loyaltypointsearned as c_loyaltypointsearned,
        c_loyaltytier as c_loyaltytier,
        c_loyaltyflag as c_loyaltyflag,
        c_loyaltypointsredeemed as c_loyaltypointsredeemed,
        c_loyaltypointsredeemedflag as c_loyaltypointsredeemedflag,
        c_devicetype as c_devicetype,
        c_fpmditem as c_fpmditem,
        c_billingaddress as c_billingaddress,
        c_seasoncd as c_seasoncd,
        c_season as c_season,
        c_seasonyear as c_seasonyear,
        c_directreturnstore as c_directreturnstore,
        c_lasttouchchannel as c_lasttouchchannel,
        c_statustype as c_statustype,
        c_statustypefm as c_statustypefm,
        c_statustypefq as c_statustypefq,
        c_statustypefy as c_statustypefy,
        c_initiative as c_initiative,
        c_campaign as c_campaign,
        c_source as c_source,
        c_offersredeemed as c_offersredeemed,
        c_offersredeemedflag as c_offersredeemedflag,
        c_rewardsredeemed as c_rewardsredeemed,
        c_rewardsredeemedflag as c_rewardsredeemedflag,
        c_offersposcodes as c_offersposcodes,
        c_rewardscodes as c_rewardscodes
    from source

)

select * from renamed
