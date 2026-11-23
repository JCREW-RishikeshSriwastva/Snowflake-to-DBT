{% set legacy_query %} -- a_query
with 
    a_renamed as (
    SELECT
		calday,
        rt_salesno,
        l.location_id   as location_key, -- because we use new dim_location which use location_id as location_key
        "Time Key"      as time_key,
        gross_shift,
        meal_hrs,
        meal_hrs_to_add_back,
        "Operating Hour"    as operating_hour,
        transfer_hrs
	FROM EDWPRD.RPT."Labor Hours" lh
    INNER JOIN EDWPRD.Data.dim_location l on lh."Location Key" = l.location_key
    {% if target.name == 'dev' %} -- Only pull the last 30 days of data in dev
        WHERE TO_DATE(CALDAY, 'YYYYMMDD') >= DATEADD('day', -30, CURRENT_DATE())
    {% endif %}
)
	SELECT
        {{ dbt_utils.generate_surrogate_key(['calday','rt_salesno','location_key','time_key']) }} as pk,
		calday,
        rt_salesno,
        location_key,
        time_key,
        gross_shift::DECIMAL(10,4),
        meal_hrs,
        meal_hrs_to_add_back,
        operating_hour,
        transfer_hrs
	FROM a_renamed
{% endset %}

{% set new_query %} -- b_query
with b_renamed as (
    SELECT
		calday,
        rt_salesno,
        "Location Key" as location_key,
        "Time Key" as time_key,
        gross_shift,
        meal_hrs,
        meal_hrs_to_add_back,
        "Operating Hour" as operating_hour,
        transfer_hrs
	FROM {{ ref('labor_hours')}}
    WHERE location_key !='-' -- filter out locations that are missing in EDWPRD.Data.dim_location
)
	SELECT
        {{ dbt_utils.generate_surrogate_key(['calday','rt_salesno','location_key','time_key']) }} as pk,
		calday,
        rt_salesno,
        location_key,
        time_key,
        gross_shift::DECIMAL(10,4),
        meal_hrs,
        meal_hrs_to_add_back,
        operating_hour,
        transfer_hrs
	FROM b_renamed
{% endset %}

{{
    audit_helper.compare_queries(
        a_query=legacy_query,
        b_query=new_query,
        primary_key = "pk",
        summarize = true
    )
}}
   