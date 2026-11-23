{% docs mif_order_type %}
Order type code for dropship partner wholesale purchase orders. Indicates which wholesale distribution channel and fulfillment store the order is processed through.
Sample values:
- US-ND-JC: Nordstrom J.Crew wholesale orders (distribution_channel W3, store_number W5WJ)
- US-ND-FA: Nordstrom Factory wholesale orders (distribution_channel W4, store_number W5WF)
- US-ND-MW: Nordstrom Madewell wholesale orders (distribution_channel W6, store_number W5WM)
{% enddocs %}

{% docs mif_dropship_company %}
The wholesale partner company that the dropship inventory is allocated to. Identifies which dropship partner the inventory units are uploaded to and sold through.
{% enddocs %}

{% docs mif_brand %}
J.Crew Group brand from the drop ship allocation source. Known values: JCREW, FACTORY, MADEWELL.
{% enddocs %}

{% docs mif_order_status %}
Current status code of the dropship partner's purchase order line item. Indicates whether the order has been released for fulfillment or shipped to the customer.
Known values:
- S: Shipped (order line has been fulfilled and shipped)
- R: Released (order line has been released to fulfillment but not yet shipped)
{% enddocs %}

{% docs mif_created_at %}
Timestamp when the drop ship allocation was created in the source system.
{% enddocs %}

{% docs mif_created_date %}
Calendar date derived from created_at. Join to dim_retail_calendar.date_key for fiscal reporting.
{% enddocs %}

{% docs mif_created_source %}
System or process that created the allocation record.
Known values: DROPSHIP_ACTIVATION_SCRIPT, Intraday Script
{% enddocs %}

{% docs mif_updated_at %}
Timestamp when the drop ship allocation was last updated in the source system.
{% enddocs %}

{% docs mif_updated_date %}
Calendar date derived from updated_at. Join to dim_retail_calendar.date_key for fiscal reporting.
{% enddocs %}

{% docs mif_updated_source %}
System or process that last updated the allocation record.
Known values: DROPSHIP_ACTIVATION_SCRIPT, Intraday Script
{% enddocs %}

{% docs mif_dropship_order_created_at %}
Parsed timestamp for when the dropship partner order line was created. Sourced from MIF nd_ord_create_dttm, which lands as varchar (e.g. 'YYYYMMDD HH24:MI:SS').
{% enddocs %}

{% docs mif_dropship_order_date %}
Calendar date derived from dropship_order_created_at. Join to dim_retail_calendar.date_key for fiscal year and period filtering.
{% enddocs %}

{% docs mif_inventory_expose_at %}
Parsed timestamp for when inventory was exposed to the dropship partner. Sourced from MIF dom_inv_expose_dttm, which lands as TEXT (e.g. 'YYYYMMDD HH24:MI:SS').
{% enddocs %}

{% docs mif_inventory_expose_date %}
Calendar date derived from inventory_expose_at. Join to dim_retail_calendar.date_key for fiscal reporting. Part of staging grain with material_id and inventory_sub_type.
{% enddocs %}
