WITH legacy_traffic_source AS(
    SELECT
        {{ dbt_utils.star(source('edw', 't_traffic')) 
        }}
    FROM {{source('edw','t_traffic')}}
),

renamed AS(
    SELECT
         plant AS store_number,
         distr_chan AS distribution_channel,
         date(calday,'YYYYMMDD') AS start_date,
         case when rt_salhour = 24 then 0
         else rt_salhour END AS sale_hour,
         (lpad(sale_hour,2,0) ||':00:00') AS start_time,
         case when to_varchar(zest_date) = '0' then '0'
         else date((zest_date),'YYYYMMDD') END AS start_date_est,
         case when zest_hr = 24 then 0
         else zest_hr END AS sale_hour_est,
         (lpad(sale_hour_est,2,0) ||':00:00') AS start_time_est,
         ztra_pos1 AS traffic_in,
         ztra_pos AS traffic_out,
         ztraffic AS ecom_traffic_count,
         reqtsn,
         record,
         datapakid,
         -- to populate with a default date when it's null in the source
       coalesce(update_ts, '1970-01-01 00:00:00') AS updated_at
    FROM legacy_traffic_source
)

    SELECT
        {{dbt_utils.generate_surrogate_key(
            ['store_number','distribution_channel','reqtsn','record','datapakid','start_date','start_time'])
        }} AS pk,
        store_number,
        distribution_channel,
        start_date,
        start_time,
        sale_hour,
        start_date_est, 
        start_time_est,
        sale_hour_est,
        traffic_in,
        traffic_out,
        ecom_traffic_count,
        updated_at
    FROM renamed

