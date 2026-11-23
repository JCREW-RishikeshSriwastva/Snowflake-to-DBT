{{
  config(
    materialized = "table"
  )
}}


select 

  seq4() as time_key,
  to_time(cast(time_key as varchar)) as time_of_day,
    
  hour(time_of_day) as hour,
  minute(time_of_day) as minute,
  second(time_of_day) as second,
    
  case when hour > 11 then 'PM' else 'AM' end as ampm,
  case when hour = 0 then 12 
      else case when hour > 12 then hour - 12 else hour end 
  end as hour_ampm,
    
  lpad(hour,2,'0') as hour_pad,
  lpad(hour_ampm,2,'0') as hour_pad_ampm,
  lpad(minute,2,'0') as minute_pad,
  lpad(second,2,'0') as second_pad
  
from table(generator(rowcount=>86400))