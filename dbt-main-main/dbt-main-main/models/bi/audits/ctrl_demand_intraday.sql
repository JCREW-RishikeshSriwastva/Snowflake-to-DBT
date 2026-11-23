{{
  config(
    materialized = "view"
  )
}}


with legacy as (

SELECT 
"Date Key" AS A_DATE,
"Hour" AS A_HOUR,
"Brand" AS A_BRAND,
DMD_ORD AS A_DMD_ORD,
DMD_U AS A_DMD_U,
DMD_R AS A_DMD_R,
DMD_C AS A_DMD_C

FROM EDWPRD.RPT."Demand - Intraday (sapcost)"

WHERE A_HOUR < {{ get_today_est('hour') }} - 1

),

new_view as (

SELECT 
"Date Key" AS B_DATE,
"Hour" AS B_HOUR,
"Distribution Channel ID" AS B_BRAND,
DMD_ORD AS B_DMD_ORD,
DMD_U AS B_DMD_U,
DMD_R AS B_DMD_R,
DMD_C AS B_DMD_C

FROM {{ ref('demand_intraday') }}

WHERE B_HOUR < {{ get_today_est('hour') }} - 1


),



final as (

SELECT 
*,
COALESCE(A_DMD_ORD,0) - COALESCE(B_DMD_ORD,0) AS DMD_ORD_DIFF,
COALESCE(A_DMD_U,0) - COALESCE(B_DMD_U,0) AS DMD_U_DIFF,
COALESCE(A_DMD_R,0) - COALESCE(B_DMD_R,0) AS DMD_R_DIFF,
COALESCE(A_DMD_C,0) - COALESCE(B_DMD_C,0) AS DMD_C_DIFF

FROM legacy A

FULL OUTER JOIN new_view B

ON A.A_DATE = B.B_DATE
AND A.A_HOUR = B.B_HOUR
AND A.A_BRAND = B.B_BRAND

WHERE 
DMD_ORD_DIFF != 0
OR DMD_U_DIFF != 0
OR DMD_R_DIFF != 0
Or DMD_C_DIFF != 0

)

select * from final




