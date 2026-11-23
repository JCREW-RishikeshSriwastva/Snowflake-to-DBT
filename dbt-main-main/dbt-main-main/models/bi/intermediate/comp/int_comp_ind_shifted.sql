{{
  config(
    materialized = "view",
    persist_docs={"columns": true}
  )
}}

-- creating a comp table that has the TY and LY comp inds
-- just doing the shifted LY for now, as its for the intraday and store ops reporting


with dates as (

    select calendar_date, ly_shft_date,fisc_year_week_desc
    
    from {{ ref('ref_date') }}

    where fisc_year_num >= 2017

),


ty_comp_inds as (

    select 
        ltrim(ty.store_number,'0') as store_number,
        ty.date_day,
        ty.is_comp_flag as is_ty_comp_ind,
        dates.fisc_year_week_desc,
        dates.ly_shft_date

    from {{ ref('store_comp') }} ty

    inner join dates
    on ty.date_day = dates.calendar_date


),


final as (

    select 
        ty.date_day,
        ty.store_number,
        ty.is_ty_comp_ind,
        ly.is_ty_comp_ind as is_ly_comp_ind,
        ly.date_day as ty_date,
        ty.fisc_year_week_desc as ty_fy_week,
        ly.ly_shft_date
    
    from ty_comp_inds ty
    
    left outer join ty_comp_inds ly
    on ty.date_day = ly.ly_shft_date
    and ty.store_number = ly.store_number
)

select * from final


