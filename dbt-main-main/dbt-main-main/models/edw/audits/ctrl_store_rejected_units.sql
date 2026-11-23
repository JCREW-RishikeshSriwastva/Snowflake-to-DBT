{{
    config(
        enabled=False
    )
}}

{% set legacy_query %}
    WITH first_load_date AS (
        SELECT MIN(last_updated)::date AS first_loaded_date 
        FROM {{ ref('store_rejected_units')}}
    )
    SELECT
        pk,
        shorted_date,
        short_location,
        fulfillment_bucket,
        reject_count
    FROM {{ ref('stg_edwprd__store_rejected_units')}}
    WHERE shorted_date >= (SELECT first_loaded_date -1 FROM first_load_date)
{% endset %}

{% set new_query %}

    SELECT
        pk,
        shorted_date,
        short_location,
        fulfillment_bucket,
        reject_count
    FROM {{ ref('store_rejected_units') }}

{% endset %}

{{
    audit_helper.compare_queries(
        a_query=legacy_query,
        b_query=new_query,
        primary_key = "pk",
        summarize = true
    )
}}