{% docs workday_employee_id %}
Unique identifier for the employee.
{% enddocs %}

{% docs workday_first_name %}
First name of the employee.
{% enddocs %}

{% docs workday_last_name %}
Last name of the employee.
{% enddocs %}

{% docs workday_store_number %}
Unique store number assigned to the location.
{% enddocs %}

{% docs workday_store %}
Store name or identifier.
{% enddocs %}

{% docs workday_district %}
District in which the store is located.
{% enddocs %}

{% docs workday_region %}
Region in which the store is located.
{% enddocs %}

{% docs workday_brand %}
Brand associated with the store.
Accepted values: Factory, Madewell, J.Crew.
{% enddocs %}

{% docs workday_original_hire_date %}
The original date when the associate was hired.
Expected type: date.
{% enddocs %}

{% docs workday_hire_date %}
The most recent hire date of the associate.
Expected type: date.
{% enddocs %}

{% docs workday_time_type %}
Specifies whether the associate is full-time or part-time.
Accepted values: Part time, Full time.
{% enddocs %}

{% docs workday_position_name %}
The job title of the associate.
{% enddocs %}

{% docs workday_associate_type %}
Classification of the associate (regular, temporary, or seasonal).
Accepted values: Regular, Temporary, Seasonal.
{% enddocs %}

{% docs workday_job_profile %}
The job profile assigned to the associate.
Accepted values: Stock Supervisor, Sales Associate, Friends & Family Associate, Stylist, Stock Associate, Store Director, Associate Manager, Visual Associate, Assistant Manager, Acting Assistant Manager, Acting Store Director.
{% enddocs %}

{% docs workday_job_family %}
Managerial or non-managerial job family type.
Accepted values: Store Management, Store Non-Management.
{% enddocs %}

{% docs workday_email_primary_work %}
Primary work email address of the associate.
{% enddocs %}

{% docs workday_employee_status %}
Current employment status.
Accepted values: Active, Withdrawn.
{% enddocs %}

{% docs workday_terminate_date %}
Date when the associate was terminated, if applicable.
Expected type: date. RAW stores this as VARCHAR; staging uses
TRY_TO_DATE(..., 'YYYY-MM-DD'). A source test fails the build when a
non-empty RAW value does not parse, so withdrawn_associates_flag cannot
silently treat leavers as active.
{% enddocs %}

{% docs workday_ingested_date %}
Calendar date of the S3 load into WORKDAY.RAW. One file lands per night
(America/New_York midnight or 1am depending on DST). Null on ~21M historical
rows that predate file-level load metadata; those rows cannot be ordered into
file generations, so snapshot SCD2 is not backfilled from RAW.
Expected type: date.
{% enddocs %}

{% docs workday_file_name %}
S3 object name for the nightly roster extract, e.g.
Workday_Store_Director_Roster_MMDDYYYY.csv.
{% enddocs %}