{{ config(materialized='table', tags=['mw']) }}

select distinct
    mastercustomerid,
    case gender
        when 'M' then 'Male'
        when 'F' then 'Female'
        else 'Missing' end as "Gender",
    case
        when month(current_date()) < right(dob, 2)::numeric
            then year(current_date()) - left(dob, 4)::numeric - 1
        else year(current_date()) - left(dob, 4)::numeric
    end as age,
    left(dob, 4)::numeric as birth_year,
    case
        when birth_year <= 1964 then 'Boomers'
        when birth_year >= 1965 and birth_year <= 1980 then 'Gen X'
        when birth_year >= 1981 and birth_year <= 1996 then 'Millennials'
        when birth_year >= 1997 and birth_year <= 2011 then 'Gen Z'
        when birth_year >= 2012 and birth_year <= year(current_date()) then 'Gen Alpha'
        else 'Missing'
    end as age_generation,
    hhi as hhi,
    case
        when hhi < 100000 then '< $100K'
        when hhi >= 100000 and hhi < 250000 then '$100K' || chr(8211) || '$249K'
        when hhi >= 250000 then '$250K+'
        else 'Missing'
    end as hhi_bucket,
    case
        when hhi < 100000 then 1
        when hhi >= 100000 and hhi < 250000 then 2
        when hhi >= 250000 then 3
        else 4
    end as hhi_bucket_sort,
    case marital_status
        when 'W' then 'Widowed'
        when 'M' then 'Married'
        when 'S' then 'Single'
        when 'D' then 'Divorced'
        else 'Missing' end as marital_status,
    case "Gender" when 'Female' then 1 when 'Male' then 2 when 'Missing' then 3 end as gender_sort,
    case age_generation
        when 'Gen Alpha' then 1
        when 'Gen Z' then 2
        when 'Millennials' then 3
        when 'Gen X' then 4
        when 'Boomers' then 5
        when 'Missing' then 6
    end as age_generation_sort
from {{ ref('stg_data_science__mw_tu_demos') }}
