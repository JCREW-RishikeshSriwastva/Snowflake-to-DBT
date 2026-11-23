{{
    config(
        enabled = false
    )
}}

{% set old_channel_forecast %}
    -- spread doesn't exist in sharepoint sheet, updated_at is a timestamp operation column
    SELECT
        {{ dbt_utils.star(from=ref('stg_edw__t_forecast_budget'), quote_identifiers=False, except=["spread", "updated_at"]) }}
    FROM {{ ref('stg_edw__t_forecast_budget') }}
    WHERE (date_day != '2000-01-01' AND date_day IS NOT NULL) 
        AND version IS NOT NULL


{% endset %}


{% set new_channel_forecast %}

    SELECT
        {{ dbt_utils.star(from=ref('channel_forecast'), quote_identifiers=False, except=["spread", "updated_at"])}}
    FROM {{ ref('channel_forecast') }}
    WHERE version IS NOT NULL
{% endset %}

{{ 
    audit_helper.compare_queries(
        a_query = old_channel_forecast,
        b_query = new_channel_forecast,
        primary_key = "PK",
        summarize = true
    ) 
}}