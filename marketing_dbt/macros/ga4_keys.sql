{#-
    GA4 session dimension keys (dim_ga4_*, fct_ga4_*, fct_transaction__jc "geo id"/"channel id"/"device id").
    channel / device keys are unchanged from USP_POPULATE_GA4.
-#}
{% macro ga4_geo_key(rel='') -%}
    {#- Legacy match: the deployed USP_POPULATE_GA4 concatenates the five geo columns without a separator inside
        HASH(...), so this is NOT the multi-argument form used for the channel and device keys. -#}
    abs(to_number(hash(
        ifnull(to_varchar({{ rel }}geo_city), '') ||
        ifnull(to_varchar({{ rel }}geo_metro), '') ||
        ifnull(to_varchar({{ rel }}geo_region), '') ||
        ifnull(to_varchar({{ rel }}geo_country), '') ||
        ifnull(to_varchar({{ rel }}geo_continent), '')
    )))
{%- endmacro %}

{% macro ga4_channel_key(rel='') -%}
    abs(to_number(hash(
        ifnull(to_varchar({{ rel }}session_source), ''),
        ifnull(to_varchar({{ rel }}session_medium), ''),
        ifnull(to_varchar({{ rel }}marketing_channel_source), '')
    )))
{%- endmacro %}

{% macro ga4_platform(rel='') -%}
    case when {{ rel }}is_app = true then 'App' else 'Web' end
{%- endmacro %}

{% macro ga4_device_key(rel='') -%}
    abs(to_number(hash(
        ifnull(to_varchar({{ rel }}device), ''),
        ifnull(to_varchar({{ ga4_platform(rel) }}), '')
    )))
{%- endmacro %}

{#- Bounded GA4 reload window: last var('ga4_reload_days') days through yesterday (YYYYMMDD keys). -#}
{% macro ga4_reload_start_date_id() -%}
    to_number(to_char(dateadd(day, -{{ var('ga4_reload_days') }}, current_date()), 'YYYYMMDD'))
{%- endmacro %}

{% macro ga4_reload_end_date_id() -%}
    to_number(to_char(dateadd(day, -1, current_date()), 'YYYYMMDD'))
{%- endmacro %}
