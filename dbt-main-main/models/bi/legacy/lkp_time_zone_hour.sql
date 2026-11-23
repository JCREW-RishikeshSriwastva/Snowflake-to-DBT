{{
  config(
    materialized = "table",
    persist_docs={"columns": true}
  )
}}

-- this table stores the various timezone codes used in our store master
-- along with the local hour to sales hour (used in reporting) translation
-- this table only ever needs to be generated once and is static



-- these two legacy tables will be switched with the new dbt generated ones when ready
-- these tables just gives us all the timezones and local hours, so we can generated this table

with store_tbl as (

    select * from {{ source('edw', 't_store') }} 

),


pos_tbl as (

    select * from {{ source('edw', 't_pos_intraday') }} 
    
    -- use a random day of pos sales data to get transaction and store info
    where calday = '20211115'
),

time_zones as (

    select 

        rt_salhour,
        zstrzone,

        case when zstrzone='EST' then 0
        else case when zstrzone='CST' then 1
        else case when zstrzone='MST' then 2
        else case when zstrzone='PST' then 3
        else 0 end end end end as hr_diff,

        -- transform the sales our to handle edge case hours
        ltrim(to_char(
        iff(iff( rt_salhour+hr_diff<0,'00',
        iff( rt_salhour+hr_diff>23,'23',
        rt_salhour+hr_diff)) = '24','00',iff( rt_salhour+hr_diff<0,'00',
        iff( rt_salhour+hr_diff>23,'23',
        rt_salhour+hr_diff))),'""09""')) as fixed_salehour

    from pos_tbl

    inner join store_tbl
    on pos_tbl.plant = store_tbl.plant

    
    

),

distinct_time_zones as (

    select distinct zstrzone,rt_salhour,fixed_salehour

    from time_zones

),


final as (

select 
zstrzone as timezone,
rt_salhour as lcl_hour,
fixed_salehour as est_hour,
try_to_number(fixed_salehour,10,0) as hour_num

from distinct_time_zones

order by zstrzone,rt_salhour

)

select * from final