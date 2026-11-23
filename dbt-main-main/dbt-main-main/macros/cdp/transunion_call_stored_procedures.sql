{% macro transuion_manual_share_jc_data_refresher() %}
    {% set call_jc_refresher_sp_query %}
        call neustar_ire.jcfa.jcfa_customer_daily_update()
    {% endset %}
    {% set jc_refresher_sp_run_result = run_query(call_jc_refresher_sp_query) %}
{% endmacro %}

{% macro transuion_manual_share_mw_data_refresher() %}
    {% set call_mw_refresher_sp_query %}
        call neustar_ire.mw.mw_customer_daily_update()
    {% endset %}
    {% set mw_refresher_sp_run_result = run_query(call_mw_refresher_sp_query) %}
{% endmacro %}

{% macro transuion_manual_share_jc_counter_update() %}
    {% set jc_counter_update_query %}
        call neustar_ire.jcfa.jcfa_increment_counter()
    {% endset %}
    {% set jc_counter_update_sp_run_result = run_query(jc_counter_update_query) %}
{% endmacro %}

{% macro transuion_manual_share_mw_counter_update() %}
    {% set mw_counter_update_query %}
        call neustar_ire.mw.mw_increment_counter()
    {% endset %}
    {% set mw_counter_update_sp_run_result = run_query(mw_counter_update_query) %}
{% endmacro %}

{% macro transuion_manual_share_jc_output_insert_into_resolved_table() %}
    {% set jc_resolved_append_query %}
        call neustar_ire.jcfa.jcfa_ire_resolved_update_daily()
    {% endset %}
    {% set jc_resolved_append_sp_result = run_query(jc_resolved_append_query) %}
{% endmacro %}

{% macro transuion_manual_share_mw_output_insert_into_resolved_table() %}
    {% set mw_resolved_append_query %}
        call neustar_ire.mw.mw_ire_resolved_update_daily()
    {% endset %}
    {% set mw_resolved_append_sp_result = run_query(mw_resolved_append_query) %}
{% endmacro %}