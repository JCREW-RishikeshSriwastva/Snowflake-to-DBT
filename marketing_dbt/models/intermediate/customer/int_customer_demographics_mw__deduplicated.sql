-- TransUnion demographics per master customer (CTE demographic in Adhoc_Customer_MW.sql).
-- Grain: one row per mastercustomerid (row with most populated attributes wins; legacy DISTINCT could duplicate).
with demos as (

    select
        mastercustomerid,
        gender,
        dob,
        try_to_number(left(dob, 4)) as birth_year,
        try_to_number(right(dob, 2)) as birth_month,
        try_to_number(hhi) as hhi,
        marital_status
    from {{ ref('stg_data_science__mw_tu_demos') }}
    where mastercustomerid is not null

),

labelled as (

    select
        mastercustomerid,
        case gender when 'M' then 'Male' when 'F' then 'Female' else 'Missing' end as gender,
        case
            when month(current_date()) < birth_month then year(current_date()) - birth_year - 1
            else year(current_date()) - birth_year
        end as age,
        birth_year,
        case
            when birth_year <= 1964 then 'Boomers'
            when birth_year between 1965 and 1980 then 'Gen X'
            when birth_year between 1981 and 1996 then 'Millennials'
            when birth_year between 1997 and 2011 then 'Gen Z'
            when birth_year >= 2012 and birth_year <= year(current_date()) then 'Gen Alpha'
            else 'Missing'
        end as age_generation,
        hhi,
        case
            when hhi < 100000 then '< $100K'
            when hhi >= 100000 and hhi < 250000 then '$100Kâ€“$249K'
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
            when 'W' then 'Widowed' when 'M' then 'Married' when 'S' then 'Single' when 'D' then 'Divorced'
            else 'Missing'
        end as marital_status,
        (iff(gender in ('M', 'F'), 1, 0) + iff(birth_year is not null, 1, 0)
            + iff(hhi is not null, 1, 0) + iff(marital_status in ('W', 'M', 'S', 'D'), 1, 0)) as populated_attribute_count
    from demos

)

select
    mastercustomerid,
    gender,
    age,
    birth_year,
    age_generation,
    hhi,
    hhi_bucket,
    hhi_bucket_sort,
    marital_status,
    case gender when 'Female' then 1 when 'Male' then 2 when 'Missing' then 3 end as gender_sort,
    case age_generation
        when 'Gen Alpha' then 1 when 'Gen Z' then 2 when 'Millennials' then 3
        when 'Gen X' then 4 when 'Boomers' then 5 when 'Missing' then 6
    end as age_generation_sort
from labelled
qualify row_number() over (partition by mastercustomerid order by populated_attribute_count desc, birth_year desc nulls last) = 1
