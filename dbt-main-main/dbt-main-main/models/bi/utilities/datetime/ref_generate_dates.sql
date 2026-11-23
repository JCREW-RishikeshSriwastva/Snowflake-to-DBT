{{
  config(
    materialized = "table"
  )
}}

-- simple date generator to create a date/fiscal year/fiscal day date spine for our 4-5-4 calendar, with occassional 53 week years.
-- this is materialized as a table, to give a good stable date spine for all downstream models, anaomolies have been seen when this is left as a view

-- this currently runs from 2010 thru 2027.  Once the next 53 week year is confirmed (2028?). we can add another set of years
-- this code can be revisited in Phase 2 to use more configuration tables and/or macroes, but this will be stable for another 3 years
-- this only needs to be run once in production, until we need 2028 or if we improve the code

-- the shift year offset field indicates how many years a given year is after a 53 week year.  It is later used in determining some of the date attributes used in reporting


select to_date(dateadd(day, seq4(), dateadd('day',-364*2,'2012-01-29'))) as date, 2012 - 2 as fisc_year_num, seq4() + 1 as fisc_day_num, 4 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',-364*1,'2012-01-29'))) as date, 2012 - 1 AS fisc_year_num, seq4() + 1 as fisc_day_num, 5 as shift_year_offset from table(generator(rowcount=>364)) union all

-- 2012 thru 2017
select to_date(dateadd(day, seq4(), '2012-01-29')) as date, 2012 AS fisc_year_num, seq4() + 1 as fisc_day_num, 0 as shift_year_offset from table(generator(rowcount=>371)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371,'2012-01-29'))) as date, 2012 + 1 AS fisc_year_num, seq4() + 1 as fisc_day_num, 1 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*1,'2012-01-29'))) as date, 2012 + 2 AS fisc_year_num, seq4() + 1 as fisc_day_num, 2 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*2,'2012-01-29'))) as date, 2012 + 3 AS fisc_year_num, seq4() + 1 as fisc_day_num, 3 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*3,'2012-01-29'))) as date, 2012 + 4 AS fisc_year_num, seq4() + 1 as fisc_day_num, 4 as shift_year_offset from table(generator(rowcount=>364)) union all

-- 2017 thru 2022
select to_date(dateadd(day, seq4(), '2017-01-29')) as date, 2017 AS fisc_year_num, seq4() + 1 as fisc_day_num, 0 as shift_year_offset from table(generator(rowcount=>371)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371,'2017-01-29'))) as date, 2017 + 1 AS fisc_year_num, seq4() + 1 as fisc_day_num, 1 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*1,'2017-01-29'))) as date, 2017 + 2 AS fisc_year_num, seq4() + 1 as fisc_day_num, 2 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*2,'2017-01-29'))) as date, 2017 + 3 AS fisc_year_num, seq4() + 1 as fisc_day_num, 3 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*3,'2017-01-29'))) as date, 2017 + 4 AS fisc_year_num, seq4() + 1 as fisc_day_num, 4 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*4,'2017-01-29'))) as date, 2017 + 5 AS fisc_year_num, seq4() + 1 as fisc_day_num, 5 as shift_year_offset from table(generator(rowcount=>364)) union all

-- 2023 thru 2027
select to_date(dateadd(day, seq4(), '2023-01-29')) as date, 2023 AS fisc_year_num, seq4() + 1 as fisc_day_num, 0 as shift_year_offset from table(generator(rowcount=>371)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371,'2023-01-29'))) as date, 2023 + 1 AS fisc_year_num, seq4() + 1 as fisc_day_num, 1 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*1,'2023-01-29'))) as date, 2023 + 2 AS fisc_year_num, seq4() + 1 as fisc_day_num, 2 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*2,'2023-01-29'))) as date, 2023 + 3 AS fisc_year_num, seq4() + 1 as fisc_day_num, 3 as shift_year_offset from table(generator(rowcount=>364)) union all
select to_date(dateadd(day, seq4(), dateadd('day',371 + 364*3,'2023-01-29'))) as date, 2023 + 4 AS fisc_year_num, seq4() + 1 as fisc_day_num, 4 AS shift_year_offset from table(generator(rowcount=>364))
