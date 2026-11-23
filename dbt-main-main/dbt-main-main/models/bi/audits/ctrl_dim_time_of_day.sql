{{
  config(
    materialized = "view"
  )
}}


with time_tbl as 
(
    select * from {{ ref('ref_time_of_day') }}  
)

SELECT 'LEGACY minus DBT' AS PASS, * FROM EDWPRD.DATA.DIM_TIME_OF_DAY
MINUS
SELECT 'LEGACY minus DBT' AS PASS, * FROM time_tbl

UNION ALL

SELECT 'DBT minus LEGACY' AS PASS, * FROM time_tbl
MINUS
SELECT 'DBT minus LEGACY' AS PASS,* FROM EDWPRD.DATA.DIM_TIME_OF_DAY