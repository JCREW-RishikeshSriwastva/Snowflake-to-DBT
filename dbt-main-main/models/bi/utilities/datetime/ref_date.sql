{{
  config(
    materialized = "table",
    persist_docs={"columns": true}
  )
}}


-- this is the basic date dimension table 
-- it is the date table referenced in all the reporting models and is the date dimension for most PBI datasets
-- it also has been referenced by SCA stored procedures


with date_base as 
(
    select * from {{ ref('int_add_base_date_fields') }}  

),

final as (

    select 

-- all columns from basic date table  
  
    d1.*, 

    
    -- this indicates if this record is an expanded (or dummy date) record.  The dim_date_exp model adds some extra dummy records to support
    -- some reporting measures
    -- added here and defaulted, so these two date tables are of same set of columns
    'N' as expand_flag,

    -- this indicates if this record should be included in PBI datasets
    case when d1.fisc_year_num between 2017 and (select fisc_year_num + 2 from date_base where calendar_date = current_date) then 'Y' else 'N' end as pbi_active,
    
    
    -- unshifted LY keys/dates

    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(to_varchar(dateadd('year',-21,d1.calendar_date), 'YYYYMMDD')) 
        else d2.date_key 
    end as ly_date_key, 

    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then dateadd('year',-21,d1.calendar_date) 
        else d2.calendar_date 
    end as ly_date,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(to_varchar(dateadd('year',-21,d1.calendar_date), 'YYYYMMDD')) 
        else d3.date_key 
    end as lly_date_key, 

    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then dateadd('year',-21,d1.calendar_date) 
        else d3.calendar_date 
    end as lly_date,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(to_varchar(dateadd('year',-21,d1.calendar_date), 'YYYYMMDD')) 
        else d4.date_key 
    end as llly_date_key, 

    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then dateadd('year',-21,d1.calendar_date) 
        else d4.calendar_date 
    end as llly_date,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(to_varchar(dateadd('year',-21,d1.calendar_date), 'YYYYMMDD')) 
        else d5.date_key 
    end as lllly_date_key, 

    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then dateadd('year',-21,d1.calendar_date) 
        else d5.calendar_date 
    end as lllly_date,  


    -- LY keys/dates shifted

    case d1.shift_mode
        when 'TY' then case when d1.fisc_week_num = 53 then d7.date_key else d2.date_key END
        when 'LY' then D6.date_key 
        else d2.date_key 
    end as ly_shft_date_key,

    case d1.shift_mode
        when 'TY' then case when d1.fisc_week_num = 53 then d7.calendar_date else d2.calendar_date END
        when 'LY' then d6.calendar_date 
        else d2.calendar_date
    end as ly_shft_date,

    case d1.shift_mode
        when 'TY' then case when d1.fisc_week_num = 53 then to_number(to_varchar(dateadd('year',-21,d1.calendar_date), 'YYYYMMDD')) else d3.date_key END
        when 'LLY' then D8.date_key 
        else d3.date_key 
    end as lly_shft_date_key,

    case d1.shift_mode
        when 'TY' then case when d1.fisc_week_num = 53 then dateadd('year',-21,d1.calendar_date) else d3.calendar_date END
        when 'LLY' then D8.calendar_date 
        else d3.calendar_date
    end as lly_shft_date,

    
    
    -- Prev Days
    
    to_number(year(dateadd('day',-1,d1.calendar_date)) || lpad(month(dateadd('day',-1,d1.calendar_date)),2,0) || lpad(day(dateadd('day',-1,d1.calendar_date)),2,0)) AS prev_date_key,
    

    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0)) 
        else to_number(year(dateadd('day',-1,d2.calendar_date)) || lpad(month(dateadd('day',-1,d2.calendar_date)),2,0) || lpad(day(dateadd('day',-1,d2.calendar_date)),2,0)) 
    end as ly_prev_date_key,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0)) 
        else to_number(year(dateadd('day',-1,d3.calendar_date)) || lpad(month(dateadd('day',-1,d3.calendar_date)),2,0) || lpad(day(dateadd('day',-1,d3.calendar_date)),2,0))
    end as lly_prev_date_key,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0)) 
        else to_number(year(dateadd('day',-1,d4.calendar_date)) || lpad(month(dateadd('day',-1,d4.calendar_date)),2,0) || lpad(day(dateadd('day',-1,d4.calendar_date)),2,0)) 
    end as llly_prev_date_key,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53  
        then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0)) 
        else to_number(year(dateadd('day',-1,D5.calendar_date)) || lpad(month(dateadd('day',-1,D5.calendar_date)),2,0) || lpad(day(dateadd('day',-1,d5.calendar_date)),2,0))
    end as lllly_prev_date_key,
    

    -- Prev Days Shifted  
    
    to_number(year(dateadd('day',-1,ly_shft_date)) || lpad(month(dateadd('day',-1,ly_shft_date)),2,0) || lpad(day(dateadd('day',-1,ly_shft_date)),2,0)) AS LY_PREV_SHFT_date_key,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0)) 
        else to_number(year(dateadd('day',-1,lly_shft_date)) || lpad(month(dateadd('day',-1,lly_shft_date)),2,0) || lpad(day(dateadd('day',-1,lly_shft_date)),2,0))
    end as lly_prev_shft_date_key,
    

    -- Next Day
    
    to_number(year(dateadd('day',1,d1.calendar_date)) || lpad(month(dateadd('day',1,d1.calendar_date)),2,0) || lpad(day(dateadd('day',1,d1.calendar_date)),2,0)) AS next_date_key,
    

    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0)) 
        else to_number(year(dateadd('day',1,d2.calendar_date)) || lpad(month(dateadd('day',1,d2.calendar_date)),2,0) || lpad(day(dateadd('day',1,d2.calendar_date)),2,0)) 
    end as ly_next_date_key,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 53 
        then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0)) 
        else to_number(year(dateadd('day',1,d3.calendar_date)) || lpad(month(dateadd('day',1,d3.calendar_date)),2,0) || lpad(day(dateadd('day',1,d3.calendar_date)),2,0))
    end as lly_next_date_key,
    
    
    -- Date Shift (TY)
    -- these are used to support reports that shift 53 weeks years into 52 weeks
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 1 then ''
        when d1.shift_mode = 'TY' then D9.fisc_qtr_desc
        else d1.fisc_qtr_desc
    end as qtr_shft,

    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 1 then ''
        when d1.shift_mode = 'TY' then D9.fisc_period_desc
        else d1.fisc_period_desc
    end as period_shft,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 1 then ''
        when d1.shift_mode = 'TY' then D9.fisc_week_desc
        else d1.fisc_week_desc
    end as week_shft,
    

    -- Date Shift LY/LLY Prev/LLY
     -- these are used to support reports that shift 53 weeks years into 52 weeks (for LY measures)
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 1 then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0))
        when d1.shift_mode = 'TY' then d10.date_key
        else ly_shft_date_key
    end as date_attr_ly_date_key,
    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 1 then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0))
        when d1.shift_mode = 'TY' then to_number(year(dateadd('day',-1,d10.calendar_date)) || lpad(month(dateadd('day',-1,d10.calendar_date)),2,0) || lpad(day(dateadd('day',-1,d10.calendar_date)),2,0))
        else ly_prev_shft_date_key
    end as date_attr_ly_prev_date_key,

    
    case when d1.shift_mode = 'TY' and d1.fisc_week_num = 1 then to_number(year(dateadd('year',-21,d1.calendar_date)) || lpad(month(dateadd('year',-21,d1.calendar_date)),2,0) || lpad(day(dateadd('year',-21,d1.calendar_date)),2,0))
        when d1.shift_mode = 'TY' then d11.date_key
        else lly_shft_date_key
    end as date_attr_lly_date_key,

    
    -- audit fields  (backward capatibility, will rework in Phase 2)
    null as batch_key,
    null as create_timestamp,
    null as update_timestamp

    
    -- Basic Date Table
    from date_base d1

    -- LY Date
    left outer join date_base d2
    on d1.fisc_day_num = d2.fisc_day_num
    and d1.fisc_year_num = d2.fisc_year_num + 1

    -- lly date
    left outer join date_base d3
    on d1.fisc_day_num = d3.fisc_day_num
    and d1.fisc_year_num = d3.fisc_year_num + 2

    -- 3ly date 
    left outer join date_base d4
    on d1.fisc_day_num = d4.fisc_day_num
    and d1.fisc_year_num = d4.fisc_year_num + 3

    -- 4ly date 
    left outer join date_base d5
    on d1.fisc_day_num = d5.fisc_day_num
    and d1.fisc_year_num = d5.fisc_year_num + 4

    -- shifted ly date
    left outer join date_base d6
    on d1.fisc_day_num = d6.fisc_day_num - 7
    and d1.fisc_year_num = d6.fisc_year_num + 1

    -- shifted ly date (week 01 of 53 week year)
    left outer join date_base d7
    on d1.fisc_day_num = d7.fisc_day_num + 364
    and d1.fisc_year_num = d7.fisc_year_num

    -- shifted lly date
    left outer join date_base d8
    on d1.fisc_day_num = d8.fisc_day_num - 7
    and d1.fisc_year_num = d8.fisc_year_num + 2
        
    -- shifted ty date
    left outer join date_base d9
    on d1.fisc_day_num = d9.fisc_day_num + 7
    and d1.fisc_year_num = d9.fisc_year_num
    
    -- shifted date shift ly
    left outer join date_base d10
    on d1.fisc_day_num = d10.fisc_day_num + 7
    and d1.fisc_year_num = d10.fisc_year_num + 1  

    -- shifted date shift lly
    left outer join date_base d11
    on d1.fisc_day_num = d11.fisc_day_num + 7
    and d1.fisc_year_num = d11.fisc_year_num + 2    


)

select * from final 
order by 1
