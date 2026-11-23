{% docs intraday_updated_at %}
the timestamp the record was added/updated to the table
{% enddocs %}

{% docs intraday_date_day %}
the date in 'YYYY-MM-DD' format
{% enddocs %}

{% docs intraday_is_comp_flag %}
Flag to check whether the store is comp or not. True:1, False:0 
{% enddocs %}

{% docs intraday_latest_fivetran_synced %}
the latest fivetran_sync value associated with the record. It could be the latest fivetran sync 
of multiple stage records depending on the model
{% enddocs %}

{% docs intraday_demand_qty %}
the quantity considered as demand for an order line.  The number will be negative for returns
{% enddocs %}

{% docs intraday_demand_cost %}
the dollar cost considered as demand for an order line.  The number will be negative for returns
{% enddocs %}

{% docs intraday_num_orders %}
count of distinct order numbers
{% enddocs %}

{% docs intraday_demand_amount %}
the dollar amount considered as demand for an order line.  The number will be negative for returns
{% enddocs %}