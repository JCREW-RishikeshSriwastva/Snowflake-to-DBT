{{
  config(
    materialized = "view",
    persist_docs={"columns": true}
  )
}}

-- generates the list of dates to be used in today's Intraday report to determine the hourly trend of sales volume
-- this trend is used to break down the store's daily forecast into hourly buckets


with date_tbl as 
(
    select * from {{ ref('ref_date') }}  
),


-- these two legacy tables will be switched to reference new sources, when required

holiday_trend as 
(
    select * from {{ source('src_data__edwprd', 'holiday_trend') }}  
),

blackout_dates as (

    select * from {{ source('src_data__edwprd', 'intraday_blackout_dates') }}  

),


todays_date as 
(
    -- this just gives us a one row table we can use later
    
    SELECT calendar_date
    FROM date_tbl
    WHERE calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp)) 
),


holiday_trend_key as 
(

    -- get datekey for any LY_DATEs in LKP_HOLIDAY_TREND (we could do a DATE_PART instead)

    SELECT 
    H.*,
    D.date_key
    FROM holiday_trend H
    LEFT OUTER JOIN date_tbl D
    ON H.LY_DATE = D.calendar_date
),


trend_to_use as (

    SELECT

    CASE WHEN B.trend_name IS NOT NULL THEN B.trend_name ELSE 'L4W' END AS trend_to_use,
    B.date_key

    FROM todays_date A

    LEFT OUTER JOIN holiday_trend_key B
    ON A.calendar_date = B.date

),


dates_for_avail_trends as (

    -- these are all the available trends and their list of dates for today
    -- one of these trends/datelist, will be picked each day, based on the existence (or not) of this day in the Holiday Trend

    SELECT 
    'LYDATE' AS trend_name,
    calendar_date as trend_as_of_date,
    date_key AS trend_date_key,
    NULL AS date_key

    FROM date_tbl 
    WHERE calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))

    UNION ALL
    
    SELECT 
    'LYFY' AS trend_name,
    calendar_date as trend_as_of_date,
    date_key AS trend_date_key,
    ly_date_key AS date_key

    FROM date_tbl 
    WHERE calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))


    UNION ALL

    SELECT 
    'LLYFY' AS trend_name,
    calendar_date as trend_as_of_date,
    date_key AS trend_date_key,
    lly_date_key AS date_key

    FROM date_tbl 
    WHERE calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))


    UNION ALL

    SELECT 
    'LYCY' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(YEAR, -1,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))


    UNION ALL

    SELECT 
    'LLYCY' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(YEAR, -2,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))


    UNION ALL

    SELECT 
    'LY365' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(DAY, -365,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))


    UNION ALL

    SELECT 
    'LLY730' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(DAY, -730,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))


    -- Dafault (L4W)

    UNION ALL


    -- for the L4W, we take the latest 4 dates, excluding any blackout dates
    
    SELECT TOP 4 * FROM ( 
    
    SELECT 
    'L4W' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(WEEK, -1,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))


    UNION ALL

    SELECT 
    'L4W' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(WEEK, -2,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))


    UNION ALL

    SELECT 
    'L4W' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(WEEK, -3,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))

    
    UNION ALL

    SELECT 
    'L4W' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(WEEK, -4,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))
    
    
    UNION ALL

    SELECT 
    'L4W' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(WEEK, -5,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))
    

    UNION ALL

    SELECT 
    'L4W' AS trend_name,
    D1.calendar_date as trend_as_of_date,
    D1.date_key AS trend_date_key,
    D2.date_key AS date_key

    FROM date_tbl D1
    INNER JOIN date_tbl D2
    ON D2.calendar_date = DATEADD(WEEK, -6,D1.calendar_date)

    WHERE D1.calendar_date = TO_DATE(convert_timezone('America/New_York',current_timestamp))  
    
    ) Z

    -- skip any blackout dates
    WHERE date_key NOT IN (SELECT date_key FROM blackout_dates)
    
    ORDER BY date_key DESC  
  

),


final as (


    SELECT 

    trend_name,
    trend_as_of_date as as_of_date,
    trend_date_key,
    CASE WHEN trend_name = 'LYDATE' THEN C.date_key ELSE T.date_key END AS date_key

    FROM trend_to_use C

    INNER JOIN dates_for_avail_trends T
    ON T.trend_name = C.trend_to_use

)


select * from final