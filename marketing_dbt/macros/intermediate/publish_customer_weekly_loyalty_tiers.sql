{% macro publish_customer_weekly_loyalty_tiers(candidates, existing_relation, incremental, brand) %}

with tiers as (

    select l.*
    from {{ candidates }} as l
    {% if incremental %}
    -- Only the rows this run needs (filtered before the ranking below, so a run does not scan the whole history):
    -- the new week(s) for everyone, plus the full history of masters that have no rows left in this table.
    where l.date > (select coalesce(max(date), '1900-01-01'::date) from {{ existing_relation }})
       or l.loyalty_id in (
            select c.c_loyaltyid
            from {{ ref('stg_cdp_' ~ brand ~ '__customer') }} as c
            inner join {{ ref('stg_cdp_' ~ brand ~ '__mastercustomer') }} as mc on mc.customerid = c.id
            where c.c_loyaltyid is not null
              and not exists (select 1 from {{ existing_relation }} as x where x.mastercustomerid = mc.mastercustomerid)
       )
    {% endif %}
    -- Legacy match: the procedure orders by tier_sort DESC, which puts an empty tier first.
    qualify row_number() over (
        partition by l.mastercustomerid, l.fiscalyear, l.fiscalweek
        order by l.tier_sort desc nulls first, l.loyalty_id desc, l.id desc
    ) = 1

)

select t.*
from tiers as t
{% if incremental %}
where
    -- new week(s) for everyone
    t.date > (select coalesce(max(date), '1900-01-01'::date) from {{ existing_relation }})
    -- full history of masters with no rows left (mapping changed -> deleted by the pre-hook, or new master)
    or (
        t.mastercustomerid is not null
        and not exists (select 1 from {{ existing_relation }} as x where x.mastercustomerid = t.mastercustomerid)
    )
{% endif %}

{% endmacro %}
