{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='event_date_id',
        on_schema_change='append_new_columns'
    )
}}

select *
from {{ ref('int_ga4_item_performance__aggregated_daily') }}
{% if is_incremental() %}
where event_date_id >= {{ ga4_reload_start_date_id() }}
{% endif %}
