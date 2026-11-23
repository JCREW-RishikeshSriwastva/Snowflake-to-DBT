

{% docs cust_transaction_email_capture_trans %}
Number of transactions where a customer's email was successfully captured.  
Calculated as the sum of transactions with `cust_party_id` not null.
{% enddocs %}

{% docs cust_transaction_total_trans %}
Total number of transactions completed for the given location and date,  
regardless of whether the email was captured.
{% enddocs %}
