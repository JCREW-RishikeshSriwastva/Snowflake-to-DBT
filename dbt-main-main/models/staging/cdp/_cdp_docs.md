{% docs cdp_crm_record_id %}
Unique Identifier representing the concatenation of customer id and address
This column is used by us to uniquely identify
each customer ID-address data that we sent to Transunion (TU) for IRE resolution purpose.
{% enddocs %}

{% docs cdp_customer_id %}
Customer ID is an identifier assigned to a customer
when they register with JCrew Group through either of the channels.
One individual can be assigned multiple IDs in case they register through
different address or contact information value.
To truly identify a customer uniquely, master_customer_id is recommended.
Originally known as SOURCECUSTOMERNUMBER'
{% enddocs %}

{% docs cdp_master_customer_id %}
Master Customer ID uniquely identifies a customer.
This ID is an output of the IRE logic which uses information available for the same customer
but under different customer IDs with slightly different addresses and contact information.
{% enddocs %}

{% docs cdp_transaction_id %}
Unique identifier of each transaction header, originally SOURCETRANSACTIONNUMBER
{% enddocs %}

{% docs cdp_transaction_id_alt %}
This field is populated with Sales force transaction number if it exists.
If not then MAO and Micros ID, originally SourceTransactionNumberAlt
{% enddocs %}

{% docs cdp_transaction_type %}
Types of transaction
{% enddocs %}

{% docs cdp_transaction_date %}
Date of transaction
{% enddocs %}

{% docs cdp_store_id %}
Identifier of store location where transaction occurs, originally SOURCEORGANIZATIONNUMBER
{% enddocs %}

{% docs cdp_employee_id %}
Identifier of employee who facilitates transaction, originally SOURCEEMPLOYEENUMBER
{% enddocs %}

{% docs cdp_private_label_card_label %}
Flag value to indicate usage of of private label credit card used in the transaction
{% enddocs %}

{% docs cdp_delivery_type %}
Indicator of delivery types
{% enddocs %}

{% docs cdp_brand %}
Product brand involved in transaction
{% enddocs %}

{% docs cdp_loyalty_points_earned %}
Loyalty points earned in transaction
{% enddocs %}

{% docs cdp_loyalty_flag %}
Loyalty ID of the customer
{% enddocs %}


{% docs cdp_loyalty_tier %}
Loyalty tier marked against the transaction. 
Values could be either of - Navy, Green, Gold, Star
{% enddocs %}

{% docs cdp_loyalty_points_redeemed %}
Loyalty points redeemed in the transaction
{% enddocs %}

{% docs cdp_loyalty_points_redeemed_flag %}
Indicator of whether loyalty points were redeemed during the transaction
{% enddocs %}

{% docs cdp_rewards_redeemed %}
Reward dollars redeemed in transaction
{% enddocs %}

{% docs cdp_rewards_codes %}
Reward codes
{% enddocs %}

{% docs cdp_offers_redeemed %}
Offer redeemed
{% enddocs %}

{% docs cdp_offers_pos_codes %}
Offer code at POS
{% enddocs %}

{% docs cdp_shopped_event_flag %}
Shopped event flag
{% enddocs %}

{% docs cdp_last_touch_channel %}
Indicates the channel name for last interaction/access
{% enddocs %}

{% docs cdp_last_touch_subschanel %}
Indicates the sub-channel name for last interaction/access
{% enddocs %}

{% docs cdp_delete_flag %}
Delete flag
{% enddocs %}

{% docs cdp_tracking_code %}
Tracking code
{% enddocs %}

{% docs cdp_initiative %}
Initiative
{% enddocs %}

{% docs cdp_campaign %}
Campaign
{% enddocs %}

{% docs cdp_source %}
Source
{% enddocs %}

{% docs cdp_last_updated_datetime %}
Last udpated timestamp of when the transaction was ingested in the source system
{% enddocs %}

{% docs cdp_customer_source %}
Indicates the source for the data - Transaction Header AG1 File
{% enddocs %}

{% docs cdp_loyalty_id %}
The loyalty ID associated with the customer, if available
{% enddocs %}
