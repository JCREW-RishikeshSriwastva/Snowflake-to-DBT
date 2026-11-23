{% docs MAO_ALLOCATED_TO_FUTURE_SUPPLY %}
indicates if the order line has been allocates to future supply of inventory that is coming in.
{% enddocs %}

{% docs MAO_BACKORDER_FILTER %}
indicates if the order line should be considered a backorder in leadership reports
{% enddocs %}

{% docs MAO_CANCELLED_ORDER_LINE_SUB_TOTAL %}
the total for the given cancelled order line
{% enddocs %}

{% docs MAO_CANCELLED_TOTAL_DISCOUNTS %}
the total discounts applied to a given cancelled order line
{% enddocs %}

{% docs MAO_CANCEL_FILTER %}
indicates if the order line should be considered cancelled in leadership reports
{% enddocs %}

{% docs MAO_DELIVERY_METHOD_ID %}
method in which the product will be delivered to the customer
{% enddocs %}

{% docs MAO_DEMAND_AMOUNT %}
the dollar amount considered as demand for an order line.  The number will be negative for returns
{% enddocs %}

{% docs MAO_DEMAND_COST %}
the dollar cost considered as demand for an order line.  The number will be negative for returns
{% enddocs %}

{% docs MAO_DEMAND_DIRECT_FILTER %}
indicates if the order line should be considered demand in leadership reports
{% enddocs %}

{% docs MAO_DEMAND_FLAG %}
indicates if the order line should be considered demand in leadership reports (this may be deprecated)
{% enddocs %}

{% docs MAO_DEMAND_HOLDING_STATUS %}
demand holding report's status
{% enddocs %}

{% docs MAO_DEMAND_QTY %}
the quantity considered as demand for an order line.  The number will be negative for returns
{% enddocs %}

{% docs MAO_DISTRIBUTION_CHANNEL_ID %}
channel of distribution channel related to the MAO order
{% enddocs %}

{% docs MAO_EMPLOYEE_NUMBER %}
number of employee on an employee order
{% enddocs %}

{% docs MAO_ENT_SELLING_FLAG %}
indicates if this order was a store
{% enddocs %}

{% docs MAO_EXT_EGCEMAIL %}
the email address of the customer on the MAO order
{% enddocs %}

{% docs MAO_EXT_ORDERCHANNEL %}
the order channel designated in MAO for the order
{% enddocs %}

{% docs MAO_EXT_ORDERSUBTYPE %}
The sub order type for the MAO order
{% enddocs %}

{% docs MAO_IS_ARCHIVED_ORG_ID %}
indicates if the org id is considered an archived org id
{% enddocs %}

{% docs MAO_IS_ARCHIVE_IN_PROGRESS %}
indicates if this order is currently in the process of being archived and physically removed from the source table
{% enddocs %}

{% docs MAO_IS_CURRENT_BACKORDER %}
indicates if this order line is currently backordered, based on fulfillment status and allocated for future supply ind
{% enddocs %}

{% docs MAO_IS_CANCELLED_RETURN_LINE %}
indicates if this order line is cancelled on a return order
{% enddocs %}

{% docs MAO_IS_CONFIRMED %}
indicates that the order has been confirm and can be processed
{% enddocs %}

{% docs MAO_IS_DROPSHIP %}
incidates if the order is a drop ship order
{% enddocs %}

{% docs MAO_IS_EVEN_EXCHANGE %}
indicates if the order line is a part of an exchange order (being a line that will shipped out)
{% enddocs %}

{% docs MAO_IS_GIFT_CARD %}
indicates if the item on the order line is a gift card
{% enddocs %}

{% docs MAO_IS_GIFT_CARD_WITH_EMAIL %}
indicates if the order line is a giftcard AND the customer's email address is present
{% enddocs %}

{% docs MAO_IS_NON_MERCH_ITEM %}
indicates that an item is not a merchandise product (eg service charge, gift card, gift box etc.)
{% enddocs %}

{% docs MAO_IS_ON_HOLD %}
indicates if the whole order is on hold
{% enddocs %}

{% docs MAO_ITEM_COST %}
the current cost of the item
{% enddocs %}

{% docs MAO_ITEM_CREATED_AT %}
the timestamp the item was created, in NY time
{% enddocs %}

{% docs MAO_ITEM_FIVETRAN_SYNCED %}
the timestamp the item record was deleted by FiveTran, in NY time
{% enddocs %}

{% docs MAO_GIFT_CARD_VALUE %}
the amount of the gift card
{% enddocs %}

{% docs MAO_ITEM_ID %}
the item associated with the order line
{% enddocs %}

{% docs MAO_ITEM_ID_JOIN %}
the join field to use when joining the order line with the mao item master
this field handles the scenario when there is a barcode but no item id on the order line
{% enddocs %}

{% docs MAO_ITEM_DESCRIPTION %}
the description of the order item
{% enddocs %}

{% docs MAO_ITEM_BARCODE %}
the barcode of the order item
{% enddocs %}

{% docs MAO_ITEM_PK %}
the internal primary key of the item in MAO
{% enddocs %}

{% docs MAO_ITEM_UPDATED_AT %}
the timestamp the item record was last updated in MAO, in NY time
{% enddocs %}

{% docs MAO_LATEST_FIVETRAN_SYNCED %}
the latter of the order header and order line fivetran sync timestamps
{% enddocs %}

{% docs MAO_LEGACY_ORDER_HEADER_STATUS %}
the desc of the status of the order header, based on the codes of the legacy Blue Martini order system
{% enddocs %}

{% docs MAO_LEGACY_ORDER_HEADER_STATUS_CD %}
the status of the order header, based on the codes of the legacy Blue Martini order system
{% enddocs %}

{% docs MAO_LEGACY_ORDER_LINE_STATUS %}
the desc of the status of the order line, based on the codes of the legacy Blue Martini order system
{% enddocs %}

{% docs MAO_LEGACY_ORDER_LINE_STATUS_CD %}
the status of the order line, based on the codes of the legacy Blue Martini order system
{% enddocs %}

{% docs MAO_LINE_FULFILL_STATUS %}
description of where in the fulfillment process the order line currently 
{% enddocs %}

{% docs MAO_LINE_FULFILL_STATUS_GROUP %}
groups fulfillment status ids (pre-released, released, fulfilled, cancel, etc)
{% enddocs %}

{% docs MAO_LINE_IS_CANCELLED %}
indicates that the order line has been cancelled
{% enddocs %}

{% docs MAO_LINE_IS_ON_HOLD %}
indicates that the order line is on hold, and cannot be processed
{% enddocs %}

{% docs MAO_LINE_MAX_FULFILLMENT_STATUS_ID %}
the code associated with where in the fulfillment process the order line is in  
| Status ID | Name |
| --------- | ----- |
| 1000 | Open |
| 1000.5 | Open |
| 1500 | Back Ordered |
| 2000 | allocated |
| 3000 | Released |
| 3500 | In process |
| 3600 | Picked |
| 3700 | Packed |
| 7000 | Fulfilled |
| 7000.100 | Ready for Pickup |
| 7500 | Delivered |
| 8000 | Pending Return |
| 8500 | Returned |
| 9000 | Cancelled |
| 11000 | Pending Return |
| 13000 | Pending Approval |
| 15000 | Received Return |
| 18000 | Returned |
| 19000 | Return Cancelled |

{% enddocs %}

{% docs MAO_LINE_MIN_FULFILLMENT_STATUS_ID %}
the code associated with where in the fulfillment process the order line is in
{% enddocs %}

{% docs MAO_LINE_RETURN_STATUS %}
for return orders, description of where the order is in the return process
{% enddocs %}

{% docs MAO_LINE_SELLING_LOCATION_ID %}
the code of the location that gets credit for the order
{% enddocs %}

{% docs MAO_LINE_SUBTOTAL_NET_DISCOUNTS %}
order line total amount, including any discounts applied
{% enddocs %}

{% docs MAO_MARKDOWN_STATUS %}
incidates if an order line item was sold at full price, on promotion, or as a markdown
{% enddocs %}

{% docs MAO_MAX_FULFILLMENT_STATUS_ID %}
the maximum fulfillment status id looking across all the lines of an order
{% enddocs %}

{% docs MAO_MAX_RETURN_STATUS_ID %}
the maximum return status id looking across all the lines of an order
{% enddocs %}

{% docs MAO_MIN_FULFILLMENT_STATUS_ID %}
the minimum fulfillment status id looking across all the lines of an order
{% enddocs %}

{% docs MAO_MIN_RETURN_STATUS_ID %}
the minimum return status id looking across all the lines of an order
{% enddocs %}

{% docs MAO_ORDER_CREATED_AT %}
the timestamp the order was created, in NY time
{% enddocs %}

{% docs MAO_ORDER_DATE %}
the date the order was created, in NY time
{% enddocs %}

{% docs MAO_ORDER_FIVETRAN_DELETED %}
the timestamp the order header record was deleted by FiveTran, in NY time
{% enddocs %}

{% docs MAO_ORDER_FIVETRAN_SYNCED %}
the timestamp the order header record was deleted by FiveTran, in NY time
{% enddocs %}

{% docs MAO_ORDER_HOUR %}
the hour the order was created, in NY time
{% enddocs %}

{% docs MAO_ORDER_ID %}
number representing an order in the MAO system
{% enddocs %}

{% docs MAO_ORDER_LINE_CREATED_AT %}
the timestamp the order line record was created, in NY time
{% enddocs %}

{% docs MAO_ORDER_LINE_FIVETRAN_DELETED %}
the timestamp the order line record was deleted by FiveTran, in NY time
{% enddocs %}

{% docs MAO_ORDER_LINE_FIVETRAN_SYNCED %}
the timestamp the order line record was deleted by FiveTran, in NY time
{% enddocs %}

{% docs MAO_ORDER_LINE_ID %}
number representing the line of a given order in the MAO system
{% enddocs %}

{% docs MAO_ORDER_LINE_PK %}
the internal primary for the order line of a given order
{% enddocs %}

{% docs MAO_ORDER_LINE_SUB_TOTAL %}
the total amount of the order line record, without taxes
{% enddocs %}

{% docs MAO_ORDER_LINE_UPDATED_AT %}
the timestamp the order line record was last updated in MAO, in NY time
{% enddocs %}

{% docs MAO_ORDER_PK %}
the internal primary for the order header record
{% enddocs %}

{% docs MAO_ORDER_SUB_TYPE %}
transformed order sub type to include more values than just the MAO standard values
{% enddocs %}

{% docs MAO_ORDER_TIME %}
the time (not including date) the order was created in MAO, in NY time
{% enddocs %}

{% docs MAO_ORDER_TYPE %}
the type of MAO order.  Current values are ORD, RET, EXC, and SRO.
{% enddocs %}

{% docs MAO_ORDER_TYPE_GROUP %}
Grouping of the order type id, to support logic and filtering
{% enddocs %}

{% docs MAO_ORDER_TYPE_ID %}
the internal order type assigned to an order in MAO
{% enddocs %}

{% docs MAO_ORDER_UPDATED_AT %}
the timestamp the order header record was last updated in MAO, in NY time
{% enddocs %}

{% docs MAO_ORG_ID %}
the organization id within MAO assigned to an order.  The org ids align with the brand codes
{% enddocs %}

{% docs MAO_ORIGINAL_UNIT_PRICE %}
the original price of the item, not the current price
{% enddocs %}

{% docs MAO_PAYMENT_STATUS %}
description of the payment status id
{% enddocs %}

{% docs MAO_PAYMENT_STATUS_ID %}
code given to the status of the payment for a given order
{% enddocs %}

{% docs MAO_PHYSICAL_ORIGIN_ID %}
the physical location that an order was fulfilled by
{% enddocs %}

{% docs MAO_PICKUP_STORE %}
the location that an order will be picked up by the customer
{% enddocs %}

{% docs MAO_QUANTITY %}
the number of units of an item id that were orders on an order line
{% enddocs %}

{% docs MAO_RETURN_FILTER %}
indicates if the order line should be considered a return in leadership reports
{% enddocs %}

{% docs MAO_RETURN_LINE_COUNT %}
the number of order lines that were returned on an order
{% enddocs %}

{% docs MAO_RETURN_TYPE %}
indicates the type of return that associated with a given order line
{% enddocs %}

{% docs MAO_SELLING_LOCATION_ID %}
the location that will get credit for the order, at the order level
{% enddocs %}

{% docs MAO_SPECIAL_HANDLING %}
any special handling assigned to a given order line
{% enddocs %}

{% docs MAO_STYLE %}
the style id associated with an item in MAO
{% enddocs %}

{% docs MAO_TOTAL_DISCOUNT_ON_ITEM %}
the total amount of discount applied to an order line
{% enddocs %}

{% docs MAO_UNIT_PRICE %}
the current price of the item on an order line
{% enddocs %}

{% docs MAO_UPC_CODE %}
the UPC or EAN code assigned to an item in MAO
{% enddocs %}

{% docs MAO_PARENT_ORDER_ID %}
for return orders, this is the order id of the original shipment 
{% enddocs %}

{% docs MAO_PARENT_ORDER_LINE_ID %}
for return orders, this is the order line id of the original shipment
{% enddocs %}

{% docs MAO_PARENT_ORDER_LINE_CREATED_AT %}
for return orders, this is when the order line id of the original shipment was created, in NY time
{% enddocs %}

{% docs MAO_PARENT_ORDER_LINE_CREATED_AT_UTC %}
for return orders, this is when the order line id of the original shipment was created, in UTC time
{% enddocs %}

{% docs MAO_CREATED_AT %}
the timestamp the record was created, in NY time
{% enddocs %}

{% docs MAO_UPDATED_AT %}
the timestamp the record was updated, in NY time
{% enddocs %}

{% docs MAO__FIVETRAN_SYNCED %}
indicates last time this record was synced from MAO to Snowflake, in NY time
{% enddocs %}

{% docs MAO__FIVETRAN_DELETED %}
indicates if record has been deleted in the MAO source system
{% enddocs %}

{% docs MAO_CREATED_AT_UTC %}
the timestamp the record was created, in native UTC time
{% enddocs %}

{% docs MAO_UPDATED_AT_UTC %}
the timestamp the record was updated, in native UTC time
{% enddocs %}

{% docs MAO__FIVETRAN_SYNCED_UTC %}
indicates last time this record was synced from MAO to Snowflake, in native UTC time
{% enddocs %}


{% docs mao_fulfillment_id %}
External or business-facing fulfillment identifier.
{% enddocs %}

{% docs mao_total_shorts_quantity %}
Number of items shorted on this fulfillment.
{% enddocs %}

{% docs mao_created_timestamp %}
Timestamp indicating when the shortage entry was recorded.
{% enddocs %}


{% docs mao_ship_from_store_number %}
ID Indicating the location origin from the shipment.
{% enddocs %}

{% docs mao_order_id %}
The unique identifier for the order at the line (fulfillment line) level.
{% enddocs %}

{% docs mao_order_line_id %}
The line identifier within the order, specifically for fulfillment lines.
{% enddocs %}

{% docs mao_fulfillment_pk %}
The internal primary key for the associated fulfillment record.
{% enddocs %}

{% docs mao_release_id %}
The release identifier assigned to this fulfillment line in MAO.
{% enddocs %}

{% docs mao_fulfillment_line_pk %}
The internal primary key for a fulfillment line record.
{% enddocs %}

{% docs mao_ful_line_shorts_fulfillment_line_pk %}
The internal primary key for a fulfillment line record, specific to the shorts (shortage) context.
{% enddocs %}

{% docs mao_fulfillment_bucket %}
Indicates whether the item was shipped or picked up in-store (BOPIS)
{% enddocs %}

{% docs mao_shorted_date %}
The date on which shorted units were recorded
{% enddocs %}

{% docs mao_packages_pk %}
Primary key of the MAO FUL_PACKAGES header table.
{% enddocs %}

{% docs mao_package_detail_pk %}
Primary key of the MAO FUL_PACKAGE_DETAIL line table (`package_detail_pk` on stg_mao__ful_package_detail).
Grain of package detail staging (not the SIT fact / regrain int grain).
{% enddocs %}

{% docs mao_package_id %}
Business-facing package / carton identifier.
{% enddocs %}

{% docs mao_ship_to_location_id %}
Destination location identifier for the package shipment.
{% enddocs %}

{% docs mao_material_id %}
SAP material identifier for the item on the package detail line (sourced from MAO ITEM_ID).
{% enddocs %}

{% docs mao_package_quantity %}
Quantity of the material on the package detail line.
{% enddocs %}

{% docs mao_package_created_by %}
User or system that created the package header record.
{% enddocs %}

{% docs mao_package_created_timestamp %}
Timestamp when the package header record was created in MAO.
{% enddocs %}

{% docs mao_package_created_date %}
Calendar date derived from the package created timestamp.
{% enddocs %}

{% docs mao_sap_user_id %}
SAP user id associated with the package (EXT_SAP_USER_ID). Stored raw without zero-padding. Blank values normalized to NULL in staging.
{% enddocs %}

{% docs mao_ext_document_id %}
External document id on the package (often a delivery / outbound document reference). Blank values normalized to NULL in staging.
{% enddocs %}

{% docs mao_tracking_number %}
Carrier tracking number for the package. Blank values normalized to NULL in staging (common for store-fulfilled packages).
{% enddocs %}

{% docs mao_last_synced_at %}
Timestamp of the last Fivetran sync for this record (renamed from _fivetran_synced).
{% enddocs %}

{% docs mao_is_deleted %}
True when Fivetran has marked this record as deleted at the source (renamed from _fivetran_deleted).
{% enddocs %}