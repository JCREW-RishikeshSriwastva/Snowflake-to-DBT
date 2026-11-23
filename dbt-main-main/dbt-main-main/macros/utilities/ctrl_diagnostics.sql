{% macro ctrl_diagnostics(a_query, b_query, primary_key, columns) %}

{%- if primary_key is string -%}
    {%- set pk_cols = [primary_key] -%}
{%- else -%}
    {%- set pk_cols = primary_key -%}
{%- endif -%}

{%- set non_pk_cols = columns -%}

with a as (

    {{ a_query }}

),

b as (

    {{ b_query }}

),

joined as (

    select
        -- pk columns (coalesce so they are always populated on a full outer join)
        {%- for col in pk_cols %}
        coalesce(a.{{ col }}, b.{{ col }}) as {{ col }},
        {%- endfor %}

        -- non-pk columns with _a / _b suffix
        {%- for col in non_pk_cols %}
        a.{{ col }} as {{ col }}_a,
        b.{{ col }} as {{ col }}_b,
        {%- endfor %}

        -- row membership flags
        (a.{{ pk_cols[0] }} is not null) as in_a,
        (b.{{ pk_cols[0] }} is not null) as in_b,

        -- true only when the pk exists on both sides and every column matches
        (
            a.{{ pk_cols[0] }} is not null
            and b.{{ pk_cols[0] }} is not null
            {%- for col in non_pk_cols %}
            and a.{{ col }} is not distinct from b.{{ col }}
            {%- endfor %}
        ) as all_cols_match

    from a
    full outer join b
        on
        {%- for col in pk_cols %}
            a.{{ col }} = b.{{ col }}{% if not loop.last %} and{% endif %}
        {%- endfor %}

),

-- one row per (pk, column) for every value mismatch where the pk exists on both sides
col_mismatches as (

    {%- for col in non_pk_cols %}
    select
        {%- for pk in pk_cols %}
        {{ pk }},
        {%- endfor %}
        '{{ col }}' as column_name,
        {{ col }}_a::varchar as a_value,
        {{ col }}_b::varchar as b_value
    from joined
    where in_a and in_b and {{ col }}_a is distinct from {{ col }}_b
    {%- if not loop.last %}
    union all
    {%- endif %}
    {%- endfor %}

),

col_mismatch_counts as (

    select
        *,
        count(*) over (
            partition by {{ pk_cols | join(', ') }}
        ) as cols_failing_for_pk
    from col_mismatches

),

-- report 1: one row per failing pk with a status label and a mismatch detail object
-- swap final select to: select * from diag_per_pk
diag_per_pk as (

    select
        {%- for col in pk_cols %}
        {{ col }},
        {%- endfor %}
        case
            when not in_a then 'not_in_old'
            when not in_b then 'not_in_new'
            else 'mismatch'
        end as status,
        -- null when pk is missing from one side; object_construct drops null values
        -- automatically so only mismatched columns appear in the output
        case
            when in_a and in_b then
                object_construct(
                    {%- for col in non_pk_cols %}
                    '{{ col }}', iff(
                        {{ col }}_a is distinct from {{ col }}_b,
                        object_construct('A', {{ col }}_a, 'B', {{ col }}_b),
                        null
                    ){% if not loop.last %},{% endif %}
                    {%- endfor %}
                )
            else null
        end as mismatch_detail
    from joined
    where not (in_a and in_b and all_cols_match)

),

-- report 2: one row per column with count of pks that mismatch on that column
--           and count where that column is the sole reason the pk fails
-- swap final select to: select * from diag_per_column
diag_per_column as (

    select
        column_name,
        count(*)                                         as count_pk_mismatches,
        count(case when cols_failing_for_pk = 1 then 1 end)       as count_is_only_mismatch
    from col_mismatch_counts
    group by column_name
    order by count_pk_mismatches desc

),

-- report 3: old vs. new values for every mismatched column, one row per (pk, column)
-- swap final select to: select * from diag_column_detail where column_name = '<col>'
diag_column_detail as (

    select
        {%- for pk in pk_cols %}
        {{ pk }},
        {%- endfor %}
        column_name,
        a_value as old_state_value,
        b_value as new_state_value
    from col_mismatches

),

-- report 4 (default): high-level row status summary
final as (

    select
        case
            when in_a and in_b and all_cols_match then '1. Matches'
            when in_a and in_b                    then '2. Mismatches'
            when in_a and not in_b                then '3. In old, not in new'
            when not in_a and in_b                then '4. Not in old, in new'
        end                                                as row_status,
        count(*)                                           as count,
        round(100.0 * count(*) / sum(count(*)) over (), 2) as percent_of_total
    from joined
    group by row_status
    order by row_status

)

select * from final

{% endmacro %}
