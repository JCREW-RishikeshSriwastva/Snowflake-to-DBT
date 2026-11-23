with source as (

    select * from {{ source('cdp_jc', 'transactionsummary') }}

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
        c_plccflag as c_plccflag,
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
        c_statustypebrand as c_statustypebrand,
        c_statustypefm as c_statustypefm,
        c_statustypefq as c_statustypefq,
        c_statustypefy as c_statustypefy,
        c_statustypebrandfm as c_statustypebrandfm,
        c_statustypebrandfq as c_statustypebrandfq,
        c_statustypebrandfy as c_statustypebrandfy,
        c_campaign as c_campaign,
        c_initiative as c_initiative,
        c_source as c_source,
        c_rewardsredeemed as c_rewardsredeemed,
        c_rewardsredeemedflag as c_rewardsredeemedflag,
        c_offersredeemed as c_offersredeemed,
        c_offersredeemedflag as c_offersredeemedflag,
        c_rewardscodes as c_rewardscodes,
        c_offersposcodes as c_offersposcodes,
        c_cobrandflag as c_cobrandflag,
        c_plccpartnerid as c_plccpartnerid,
        c_cobrandpartnerid as c_cobrandpartnerid
    from source

)

select * from renamed
