{#- Tier codes / sorts used by the loyalty procedures. Numbers are kept exactly because BI sorts on them. -#}

{#- Weekly snapshot tier_sort (higher = better). -#}
{% macro loyalty_tier_sort(col, program) -%}
    {%- if program == 'jc' -%}
    case {{ col }} when 'Green' then 1 when 'Navy' then 2 when 'Gold' then 3 end
    {%- else -%}
    case {{ col }} when 'Insider' then 1 when 'Star' then 2 when 'Icon' then 3 when 'Icon+' then 4 end
    {%- endif -%}
{%- endmacro %}

{#- Numeric tier code used in "Hash Key - Loyalty Tier" (JCFA 6-9, MW 1-5). -#}
{% macro loyalty_tier_code(col, program) -%}
    {%- if program == 'jc' -%}
    case {{ col }} when 'Green' then 6 when 'Navy' then 7 when 'Gold' then 8 else 9 end
    {%- else -%}
    case {{ col }} when 'Insider' then 1 when 'Star' then 2 when 'Icon' then 3 when 'Icon+' then 4 else 5 end
    {%- endif -%}
{%- endmacro %}

{#- Brand normalisation used for J.Crew loyalty customers. -#}
{% macro jcfa_loyalty_brand(col) -%}
    case
        when {{ col }} in ('FA', 'fa', 'factory') then 'FA'
        when {{ col }} in ('JC', 'jc', 'jcrew') then 'JC'
    end
{%- endmacro %}
