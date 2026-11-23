SELECT 
    calendar_day AS "CALDAY",
    trans_store AS "Trans Store",
    home_store AS "Home Store",
    associate_number as "RT_SALESNO",
    SUM(number_of_applications) AS "JCC # OF Apps"
FROM {{ ref('jccc_applications') }}
WHERE calendar_day >= DATE('20230101', 'YYYYMMDD')
GROUP BY ALL