{% set legacy_query %}
	SELECT
        "SAP #",
        "SAP # 6-Digit Key",
        "Associate Name",
        "Home Store",
        "Job Title",
        "Email Address",
        "Job Title Sort",
        "ROW_NUM",
        "Withdrawn Associates Flag",
        "Time Type"
	FROM EDWPRD.RPT."Store Associates"
{% endset %}

{% set new_query %}
	SELECT
        "SAP #",
        "SAP # 6-Digit Key",
        "Associate Name",
        "Home Store",
        "Job Title",
        "Email Address",
        "Job Title Sort",
        "ROW_NUM",
        "Withdrawn Associates Flag",
        "Time Type"
	FROM {{ ref('bi_store_associates') }}
{% endset %}

{{
    audit_helper.compare_queries(
        a_query=legacy_query,
        b_query=new_query,
        primary_key = "SAP #",
        summarize = true
    )
}}