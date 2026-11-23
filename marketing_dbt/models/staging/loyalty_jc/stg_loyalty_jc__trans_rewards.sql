with source as (

    select * from {{ source('loyalty_jc', 't_loy_trans_rewards') }}

),

renamed as (

    select
        source as source,
        transactionid as transactionid,
        brand as brand,
        distr_chan as distr_chan,
        orderdate as orderdate,
        tier as tier,
        rewards as rewards
    from source

)

select * from renamed
