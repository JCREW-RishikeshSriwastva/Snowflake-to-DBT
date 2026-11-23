{% docs POSP_Organization_ID %}
Unique identifier of an organization within the POSP data system
{% enddocs %}

{% docs POSP_Party_ID %}
Represents the unique identifier of a person/entity with the CRM system for POS
{% enddocs %}

{% docs POSP_Store_Number %}
The Store_Number represents the numeric identifier of a physical retail store location where a transaction occurred
{% enddocs %}

{% docs POSP_Workstation_ID %}
Numerical ID that represents a specific checkout station within a physical store
{% enddocs %}

{% docs POSP_Business_Date %}
The accounting date that a transaction is accredited to.
This can vary from the End_Datetime because of timezones and modifications to the transaction.
Timestamp is not reported.
{% enddocs %}

{% docs POSP_Transaction_Sequence %}
The sequence number of the transaction. Used as a component of identifying a unique transaction.
{% enddocs %}

{% docs POSP_Retail_Transaction_Line_Item_Sequence %}
This represents the line item of a purchase in a single transaction/receipt. It can't be less than 1.
{% enddocs %}

{% docs POSP_Void_Flag %}
Flag indicating whether the transaction line item was voided.
{% enddocs %}

{% docs POSP_Item_ID %}
The unique identifier for the item
{% enddocs %}

{% docs POSP_Transaction_ID %}
Unique key for the table created by generating an ID from Organization_ID, Store_Number, Business_Date, Workstation_ID, and the Transaction Sequence
{% enddocs %}

{% docs POSP_Line_Item_ID %}
Unique key for line item tables created by generating an ID from Organization, Store_Number, Business_Date, Workstation_ID, Transaction_Sequence, and Retail_Transaction_Line_Item_Sequence
{% enddocs %}

{% docs POSP_Sale_Hour %}
The hour of the sale in 24 hour time format
{% enddocs %}

{% docs POSP_Merchandise_Level_3 %}
The merchandise level 3 classification. If it is not NULL then the code should be 5 digits long and start with the Merch_Level_2 information
{% enddocs %}

{% docs POSP_Merchandise_Level_4 %}
The merchandise level 4 classification. If it is not NULL then the code should be 7 digits long and start with the Merch_Level_2 information
{% enddocs %}

{% docs POSP_Calendar_Day %}
Date representation of when the traffic or transaction occured in YYYY-MM-DD format
{% enddocs %}

{% docs POSP_Sale_Type_Code %}
Sale_Line_Item_type_Code codesimplified to:
    - IN_STORE (representing that the line item was within the store)
    - SS_ORDER (item was not in stock in store and ordered online)
    - Blank string for all other types of sales
{% enddocs %}

{% docs POSP_End_Datetime %}
Timestamp of when the transaction closed, in the local timezone of the store.
{% enddocs %}

{% docs POSP_Sale_Line_Item_Type_Code %}
The type of sale of the lineitem such as "Presale" or "Order"
{% enddocs %}

{% docs POSP_Transaction_Type_Code %}
Code describing what type of transaction the row represents i.e "Retail Sale"
{% enddocs %}

{% docs POSP_Transaction_Status_Code %}
Status of the transaction, such as "Complete" or "Cancelled"
{% enddocs %}

{% docs POSP_last_synced_at %}
Fivetran last synced at timestamp, representing last time row was created or updated
{% enddocs %}