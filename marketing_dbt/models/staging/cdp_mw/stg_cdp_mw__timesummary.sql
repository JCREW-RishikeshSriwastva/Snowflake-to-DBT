with source as (

    select * from {{ source('cdp_mw', 'timesummary') }}

),

renamed as (

    select
        id as id,
        dateinunix as dateinunix,
        year as year,
        fiscalyear as fiscalyear,
        fiscalquarter as fiscalquarter,
        fiscalmonth as fiscalmonth,
        fiscalweek as fiscalweek,
        fiscaldayofmonth as fiscaldayofmonth,
        fiscaldayofweek as fiscaldayofweek
    from source

)

select * from renamed
