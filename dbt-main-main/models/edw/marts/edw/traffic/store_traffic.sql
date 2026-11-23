{{
    config(
        materialized = 'incremental',
        unique_key = 'pk',
        incremental_strategy = 'merge'
    )
}}

/*
    Keeping the Steps performed for timezones, for future ref:
    1. Confirm that the start_time (Varchar) column from Device_batch is coming in via the store's local time
        IF YES:
            2. Grab the snowflake_timezone column from T_Store
            3. LEFT JOIN the store_timezone lookup cte to your source data on plant = store_id
            4. Use convert_from_ntz_by_timezone function, passing in snowflake_timezone column
            5. Use the above macro on the columns that you need and append <<orginal_column_name>> + "_est"

        You need a dat_type timestamp to use CONVERT_TIMEZONE in Snowflake so if your components are strings
            1. Create a string representation of the timestamp
            2. Cast that string into an actual timestamp
            3. Profit aka use CONVERT_TIMEZONE function

Reference: int_intraday_aggreagate_jcr_Traffic:
        IFF(SUBSTR(traffic_time, 9, 5) = '24:00', '00:00', SUBSTR(traffic_time, 9, 5)) AS time_portion,
        CAST(calendar_day AS varchar) || ' ' || time_portion || ':00' AS timestamp_string,
        TO_TIMESTAMP_NTZ(timestamp_string) AS actual_timestamp,
        {{ convert_from_ntz_by_timezone(timestamp_col='actual_timestamp') }} AS actual_timestamp_est,

*/

WITH store_timezones AS (
    SELECT
        store_number,
        country,
        distribution_channel,
        snowflake_timezone
    FROM {{ ref('store') }}
),

-- get stuff from staging
initial_store_traffic AS (

    SELECT
        pk,
        store_number,
        test_plant_id,
        start_date,
        start_time,
        sum(traffic_in) AS traffic_in,
        sum(traffic_out) AS traffic_out,
        updated_at,
        EXTRACT(HOUR FROM start_time) AS sale_hour

    FROM {{ ref('stg_loyalty__prd_st_device_batch') }}
    LEFT JOIN {{ ref('test_plants') }}
    ON store_number = test_plant_id
    WHERE test_plant_id is NULL  -- ignore invalid store ids: test stores, etc
    and store_number not in ('1277','724')   -- ignore hawai stores as using CTE store_hawai for that
    GROUP BY ALL
),

--get hawai store details

store_hawai AS( --stg_loyalty__prd_st_device_realtime.sql
    SELECT
        pk,
        store_number,
        start_date,
         /*
            losing the minute part in start_time for parity with legacy data for rank func to work
            didn't do this in staging as we still want to keep there what raw data has
        */
        TIME_FROM_PARTS(DATE_PART('HOUR', start_time), 0, 0) AS start_time,
        sum(traffic_in) AS traffic_in,
        sum(traffic_out) AS traffic_out,
        updated_at,
        EXTRACT(HOUR FROM start_time) AS sale_hour

    FROM {{ ref('stg_loyalty__prd_st_device_realtime') }}
    WHERE store_number in ('1277','724')  group by all
    
),

store_traffic AS(
    SELECT * EXCLUDE(test_plant_id) FROM initial_store_traffic
    UNION ALL 
    SELECT * FROM store_hawai
),
-- join the staging stuff with store to get the required additional columns - distr channel and country
store_join AS (
   SELECT
    pk,
    t.store_number,
    t.start_date,
    t.start_time,
    t.sale_hour,
    t.traffic_in,
    t.traffic_out,
    st.distribution_channel,
    st.country,
    st.snowflake_timezone,
    t.updated_at

FROM store_traffic AS t
LEFT OUTER JOIN store_timezones as st
    ON t.store_number = st.store_number
),

--calc the additional est date/time/hour columns
 calc_timezone AS (
    SELECT
        pk,
        sj.store_number,
        sj.distribution_channel,
        sj.start_date,
        sj.start_time,
        sj.sale_hour,
        -- concatenating date and time parts and changing format to timestamp
        TO_TIMESTAMP_NTZ((TO_VARCHAR(sj.start_date) || ' ' || SUBSTR(sj.start_time, 1, 2) || ':00')) AS actual_timestamp,
        -- converting the timestamp from ntz to est timezone
        {{ convert_from_ntz_by_timezone(timestamp_col = 'actual_timestamp') }} AS actual_timestamp_est,
        DATE(actual_timestamp_est) AS start_date_est,
        TIME(actual_timestamp_est) AS start_time_est,
        EXTRACT(HOUR FROM start_time_est) AS sale_hour_est,
        sj.traffic_in,
        sj.traffic_out,
        sj.snowflake_timezone,
        sj.country,
        sj.updated_at

    FROM store_join AS sj

),

-- get everything together and rearrange columns
store_traffic_combined AS (
    SELECT
        pk,
        {{ dbt_utils.generate_surrogate_key
        (['store_number', 'start_date','start_time','sale_hour',]) }} as uid, -- created a local pk for dedup later
        ct.store_number,
        ct.distribution_channel,
        ct.start_date,
        ct.start_date_est,
        ct.start_time,
        ct.start_time_est,
        ct.sale_hour,
        ct.sale_hour_est,
        ct.traffic_in,
        ct.traffic_out,
        ct.country,
        'shoppertrak' as Source,
        ct.updated_at

    FROM calc_timezone AS ct
),
-- get historical data
store_traffic_historical AS(
    SELECT
        pk,
         {{ dbt_utils.generate_surrogate_key
         (['th.store_number', 'start_date','start_time','sale_hour']) }} as uid, -- created a local pk for dedup later
        th.store_number,
        th.distribution_channel,
        th.start_date,
        th.start_date_est,
        th.start_time,
        th.start_time_est,
        th.sale_hour,
        th.sale_hour_est,
        th.traffic_in,
        th.traffic_out,
        st.country,
        't_traffic' as Source,
        th.updated_at

    FROM {{ ref('stg_edw__t_traffic') }} th
    LEFT OUTER JOIN store_timezones AS st
    ON th.store_number = st.store_number
    WHERE th.distribution_channel in ('R3','F4','R6')
),
-- Union the shoppertrak(new) and edw(historical) data. This will have duplicate records
store_traffic_union AS(
    SELECT * FROM store_traffic_combined
    {% if not is_incremental() %}
    UNION ALL
    SELECT * FROM store_traffic_historical
    {% endif %}
),
    /*
        removing duplicates, giving priority to rows with source = shoppertrak
        when we also have records with source = t_traffic in the same pk group/partition
    */
store_traffic_final AS(
    SELECT *
    FROM store_traffic_union
    QUALIFY RANK() OVER (PARTITION BY uid
        ORDER BY CASE WHEN source = 'shoppertrak' THEN 1
                 ELSE 2 END) = 1
)

SELECT * EXCLUDE(uid) FROM store_traffic_final
