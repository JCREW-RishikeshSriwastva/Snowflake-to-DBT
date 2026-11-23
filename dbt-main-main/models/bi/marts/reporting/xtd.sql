{{
  config(
    materialized = "view",
    persist_docs={"columns": true}
  )
}}

-- this is the XTD view used in PBI 


select 
as_of_date_text AS "XTD Date",
as_of_date_text AS "As Of Name",
as_of_date AS "As Of Date",
as_of_date_sort AS "As Of Date Sort",
xtd_name_sort AS "XTD Name Sort",
xtd_name AS "XTD Name",
xtd_name_date AS "XTD Name Date",
xtd_name_date AS "XTD",
xtd_name_date_SORT AS "XTD Name Date Sort",
basic_xtd AS "Basic Flag",
xtd_date_key AS "XTD Date Key",
date_key AS "Date Key",

-- extra test only columns for Dev
case when xtd_name_date IN ('PD','WTD','MTD','QTD','STD','YTD','LW','WTD (LW)','MTD (LW)','QTD (LW)','STD (LW)','YTD (LW)') then 'Optimized XTDs Only' else NULL end as "Optimized XTDs",
case when xtd_name_date IN ('PD','WTD','MTD','QTD','STD','YTD','LW','WTD (LW)','MTD (LW)','QTD (LW)','STD (LW)','YTD (LW)') then xtd_name_date else NULL end as "XTD2",
case xtd_name_date
    when 'PD' then 1
    when 'WTD' then 2
    when 'MTD'  then 3
	when 'QTD'  then 4
	when 'STD' then 5 
	when 'YTD' then 6 
	when 'LW' then 7 
	when 'WTD (LW)' then 8 
	when 'MTD (LW)' then 9 
	when 'QTD (LW)' then 10 
	when 'STD (LW)' then 11
	when 'YTD (LW)' then 12
	else 0 
end as "XTD2 Sort",

case when xtd_name = 'PD' then 'DAY' else xtd_name end as "XTD Name2"


from {{ ref('lkp_xtd_date') }}