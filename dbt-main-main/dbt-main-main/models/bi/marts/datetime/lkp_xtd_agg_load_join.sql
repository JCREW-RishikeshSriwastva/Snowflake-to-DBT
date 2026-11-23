{{
  config(
    materialized = "table"
  )
}}

-- macro insight
--   create_xtd_agg_load_join(year_mode,to_xtd_name_date,xtd_date_key,date_key,cte_name,xtd_name,lower_xtd_name,date_compare_field,is_not_null,skip_53,eow)


with dates as (

    select * from {{ ref('ref_date') }}  
    
    where pbi_active = 'Y'

),


xtd_agg_dates as (

    select * from {{ ref('int_xtd_create_agg_dates_min_max') }}  

),


final as (

-- TY SECTION

{{ create_xtd_agg_load_join('TY','','min_xtd_date_key','date_key','xtd_agg_dates','YTD (LW)','STD (LW)','date_key','','','') }} union all
{{ create_xtd_agg_load_join('TY','','min_xtd_date_key','date_key','xtd_agg_dates','STD (LW)','QTD (LW)','date_key','','','') }} union all
{{ create_xtd_agg_load_join('TY','','min_xtd_date_key','date_key','xtd_agg_dates','QTD (LW)','MTD (LW)','date_key','','','') }} union all
{{ create_xtd_agg_load_join('TY','','min_xtd_date_key','date_key','xtd_agg_dates','MTD (LW)','LW','date_key','','','') }} union all
{{ create_xtd_agg_load_join('TY','','min_xtd_date_key','date_key','xtd_agg_dates','LW','WTD','date_key','','','') }} union all
{{ create_xtd_agg_load_join('TY','','min_xtd_date_key','date_key','xtd_agg_dates','WTD','WTD','max_xtd_date_key','','','') }} union all
{{ create_xtd_agg_load_join('TY','PD','max_xtd_date_key','date_key','xtd_agg_dates','WTD','WTD','max_xtd_date_key','Y','','') }} union all



-- LY SECTION  (UNSHIFTED) 

{{ create_xtd_agg_load_join('LY','','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','YTD (LW)','STD (LW)','ly_date_key_uns','','','') }} union all
{{ create_xtd_agg_load_join('LY','','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','STD (LW)','QTD (LW)','ly_date_key_uns','','','') }} union all
{{ create_xtd_agg_load_join('LY','','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','QTD (LW)','MTD (LW)','ly_date_key_uns','','','') }} union all
{{ create_xtd_agg_load_join('LY','','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','MTD (LW)','LW','ly_date_key_uns','','','') }} union all
{{ create_xtd_agg_load_join('LY','','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','LW','WTD','ly_date_key_uns','','Y','') }} union all
{{ create_xtd_agg_load_join('LY','','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','WTD','WTD','max_ly_xtd_date_key_uns','','Y','') }} union all
{{ create_xtd_agg_load_join('LY','PD','max_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','WTD','WTD','max_ly_xtd_date_key_uns','Y','Y','') }} union all



-- LY SHFT SECTION - Has extra dates to support shifted LY scenarios (split most into two sections to handle the week shift)

{{ create_xtd_agg_load_join('LY SHFT','YTD (LW) WK1','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','YTD (LW)','STD (LW)','ly_date_key_uns','','','<=') }} union all
{{ create_xtd_agg_load_join('LY SHFT','','min_ly_xtd_date_uns_next_sun','ly_date_key_uns','xtd_agg_dates','YTD (LW)','STD (LW)','ly_date_key_uns','','','>') }} union all
{{ create_xtd_agg_load_join('LY SHFT','STD (LW) WK1','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','STD (LW)','QTD (LW)','ly_date_key_uns','','','<=') }} union all
{{ create_xtd_agg_load_join('LY SHFT','','min_ly_xtd_date_uns_next_sun','ly_date_key_uns','xtd_agg_dates','STD (LW)','QTD (LW)','ly_date_key_uns','','','>') }} union all
{{ create_xtd_agg_load_join('LY SHFT','QTD (LW) WK1','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','QTD (LW)','MTD (LW)','ly_date_key_uns','','','<=') }} union all
{{ create_xtd_agg_load_join('LY SHFT','','min_ly_xtd_date_uns_next_sun','ly_date_key_uns','xtd_agg_dates','QTD (LW)','MTD (LW)','ly_date_key_uns','','','>') }} union all
{{ create_xtd_agg_load_join('LY SHFT','MTD (LW) WK1','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','MTD (LW)','LW','ly_date_key_uns','','','<=') }} union all
{{ create_xtd_agg_load_join('LY SHFT','','min_ly_xtd_date_uns_next_sun','ly_date_key_uns','xtd_agg_dates','MTD (LW)','LW','ly_date_key_uns','','','>') }} union all
{{ create_xtd_agg_load_join('LY SHFT','','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','LW','WTD','ly_date_key_uns','','Y','') }} union all
{{ create_xtd_agg_load_join('LY SHFT','','min_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','WTD','WTD','max_ly_xtd_date_key_uns','','Y','') }} union all
{{ create_xtd_agg_load_join('LY SHFT','PD','max_ly_xtd_date_key_uns','ly_date_key_uns','xtd_agg_dates','WTD','WTD','max_ly_xtd_date_key_uns','Y','Y','') }} union all


-- LY SHFT SECTION (cont) 

-- there are four additional special sections, to fully support the shifted year as the LY

-- WTD (rest): get the LY shifted LW dates not in the WTD, and still in the same week as the LW
-- WTD (shift): get the LY shifted WTD dates, not in PD, and where the shifted date not = non shifted date 
-- PD (shift): get the max date from the shifted WTD, where shifted date not = non shifted date
-- WTD (shift): needed a special WTD (shift) for the first week of year after the shifting year is done (e.g 2025,2031)


{{ create_xtd_agg_load_join_shift('b','LY SHFT','WTD (rest)','max_ly_xtd_date_key_uns_next_day','xtd_agg_dates','','LW','>=','max_ly_xtd_date_key_uns_next_day','ly_shft_date_key','<=','min_ly_xtd_date_uns_eow') }} union all
{{ create_xtd_agg_load_join_shift('a','LY SHFT','WTD (shift)','min_ly_shft_xtd_date_key','xtd_agg_dates','','WTD','!=','max_ly_shft_xtd_date_key','ly_date_key_uns','!=','ly_shft_date_key') }} union all
{{ create_xtd_agg_load_join_shift('a','LY SHFT','PD (shift)','max_ly_shft_xtd_date_key','xtd_agg_dates','','WTD','=','max_ly_shft_xtd_date_key','ly_date_key_uns','!=','ly_shft_date_key') }} union all
{{ create_xtd_agg_load_join_shift('a','LY SHFT','WTD (shift)','min_ly_shft_xtd_date_key','xtd_agg_dates','Y','LW','!=','max_ly_shft_xtd_date_key','ly_date_key_uns','!=','ly_shft_date_key') }} 



)

select * from final

order by 
as_of_date_text,
year_mode desc, 
load_into_date_key,
date_key