{% docs int_store_dedupe_associates %}
Current store associates from the latest Workday roster file, with SAP keys,
job-title sort, withdrawn flag, and a synthetic HOUSE row. The model name
still says "dedupe" but it no longer row-numbers: the latest file is unique
on employee_id. store_associates.sap_number is tested unique so an
employee_id of '000000' cannot collide with the HOUSE row.
{% enddocs %}

{% docs int_store_sap_number %}
SAP number with leading zeros.
{% enddocs %}

{% docs int_store_sap_number_6_digit_key %}
6-digit SAP number.
{% enddocs %}

{% docs int_store_associate_name %}
Full name of the associate.
{% enddocs %}

{% docs int_store_home_store %}
Home store number of the associate.
{% enddocs %}

{% docs int_store_job_title_sort %}
Sorting key for job titles: 1 for 'Store Director', 2 for 'Associate Manager' 3 for 'Assistant Manager', and 4 for other cases
{% enddocs %}

{% docs int_withdrawn_associates_flag %}
Indicates whether an associate is withdrawn.
{% enddocs %}