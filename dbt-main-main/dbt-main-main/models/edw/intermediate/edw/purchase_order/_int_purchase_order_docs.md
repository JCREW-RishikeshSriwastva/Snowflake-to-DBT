{% docs purchase_order_material_id %}
Material ID. For exploded children, this is the component material from BOM.
For prepack parents and original generics, this is the material from the PO line.
{% enddocs %}

{% docs purchase_order_prepack_material_id %}
Prepack parent material ID. 
- NULL for original generics
- Self (material_id) for prepack parents
- Parent prepack material_id for exploded children
{% enddocs %}

{% docs purchase_order_expected_delivery_date %}
Expected delivery date from schedule lines (EKET).
Maximum expected_delivery_date across all schedule lines for the PO line item.
{% enddocs %}

{% docs purchase_order_original_ship_date %}
Initially planned ship date for the purchase order line item.
{% enddocs %}

{% docs purchase_order_revised_ship_date %}
Revised ship date for the purchase order line item.
{% enddocs %}

{% docs purchase_order_currency_type %}
Currency type indicator: '10' for non-USD currencies, '20' for USD.
{% enddocs %}

{% docs purchase_order_sourcing_type %}
Sourcing type indicator: 'DO' for domestic, 'IM' for import.
{% enddocs %}

{% docs purchase_order_net_price %}
Net price per unit. For exploded children, this is prorated from parent's total FOB cost.
For original generics and prepack parents, this is the actual net_price from the PO line.
{% enddocs %}

{% docs purchase_order_material_category %}
Material category: '02' for generics/exploded children, '11' for prepack parents.
{% enddocs %}

{% docs purchase_order_initial_price %}
Initial/List price from T_PRICING table (ZOPR condition type) at style level.
Retrieved for sales_organization = 'S200' and valid_to >= CURRENT_DATE.
{% enddocs %}

{% docs purchase_order_distribution_channel %}
Distribution channel from store table.
{% enddocs %}

{% docs purchase_order_sales_organization %}
Sales organization from store table.
{% enddocs %}

{% docs purchase_order_customer_id %}
Customer ID from store table.
{% enddocs %}

{% docs purchase_order_local_currency %}
Local currency from company code table (T001).
{% enddocs %}

{% docs purchase_order_secondary_vendor_id %}
Secondary vendor/agent ID from EKPA table (partner_function = 'ZG').
{% enddocs %}

{% docs purchase_order_commodity_code %}
Commodity code from foreign trade table (EIPO) joined using purchase_line_item_id.
{% enddocs %}

{% docs purchase_order_material_origin_country %}
Material origin country from foreign trade table (EIPO) joined using parent_line_item_id.
{% enddocs %}

{% docs purchase_order_misc_charge_percent %}
Miscellaneous charges percentage rate. 
- 0 for prepack parents
- Inherited from parent for exploded children
- From conditions table for original generics
{% enddocs %}

{% docs purchase_order_duty_percent %}
Duty percentage rate. Same logic as misc_charge_percent.
{% enddocs %}

{% docs purchase_order_commission_percent %}
Commission percentage rate. Same logic as misc_charge_percent.
{% enddocs %}

{% docs purchase_order_broker_fee_percent %}
Broker fee percentage rate. Same logic as misc_charge_percent.
{% enddocs %}

{% docs purchase_order_freight_rate %}
Freight rate (per-unit, not percentage). Same logic as misc_charge_percent.
{% enddocs %}

{% docs purchase_order_misc_charge_amount %}
Miscellaneous charges amount in dollars.
- 0 for prepack parents
- Prorated from parent for exploded children
- For GENERIC rows: net_price * misc_charge_percent * quantity / 1000
  - In open orders: quantity = calculated_remaining_quantity
  - In goods receipt: quantity = receipt_quantity (per event)
{% enddocs %}

{% docs purchase_order_duty_amount %}
Duty amount in dollars. Same calculation logic as misc_charge_amount (uses duty_percent instead).
{% enddocs %}

{% docs purchase_order_commission_amount %}
Commission amount in dollars. Same calculation logic as misc_charge_amount (uses commission_percent instead).
{% enddocs %}

{% docs purchase_order_broker_fee_amount %}
Broker fee amount in dollars. Same calculation logic as misc_charge_amount (uses broker_fee_percent instead).
{% enddocs %}

{% docs purchase_order_freight_amount %}
Freight amount in dollars.
- 0 for prepack parents
- Prorated from parent for exploded children
- For GENERIC rows: freight_rate * quantity
  - In open orders: quantity = calculated_remaining_quantity
  - In goods receipt: quantity = receipt_quantity (per event)
{% enddocs %}

{% docs purchase_order_product_key %}
Surrogate key for product dimension.
{% enddocs %}

{% docs purchase_order_location_key %}
Surrogate key for store dimension.
{% enddocs %}

{% docs purchase_order_row_type %}
Classifies each row into PARENT, CHILD OR GENERIC.
{% enddocs %}

{% docs purchase_order_is_prepack_parent %}
If true it means the row represents a prepack parent that contains exploded children.
If false it means the row is sku / component sku level and represents either exploded child or generic.
Used to split int_purchase_order__prepare_open_orders into mart views: open_purchase_orders_sku (FALSE) and open_purchase_orders_prepack (TRUE).
Excluded from mart views as redundant.
{% enddocs %}

{% docs purchase_order_remaining_quantity %}
Remaining quantity for GENERIC and CHILD rows (row_type != 'PARENT').
GENERIC rows: Remaining quantity from EKET schedule lines.
CHILD rows: Exploded units from BOM calculation (prepack_qty * component_qty).
PARENT rows: Always 0 (use remaining_quantity_prepack instead).
Use Case: Sum this field to get total remaining units for actual sellable SKUs.
{% enddocs %}

{% docs purchase_order_remaining_quantity_prepack %}
Remaining quantity for PARENT rows ONLY (row_type='PARENT').
PARENT rows: Remaining prepack count from EKET.
All other rows: Always 0.
Use Case: Sum to get total remaining prepacks (not individual units).
{% enddocs %}

{% docs purchase_order_remaining_amount %}
FOB (Free On Board) cost for GENERIC and CHILD rows (row_type != 'PARENT').
Calculated as: remaining_quantity * net_price.
GENERIC rows: Uses actual EKET remaining_quantity and PO net_price.
CHILD rows: Uses exploded units and prorated net_price from parent.
PARENT rows: Always 0 (use remaining_amount_prepack instead).
Definition: FOB cost = net product cost only, excluding landing costs.
Use Case: Sum to get total FOB liability for non-prepack items. For total FOB: SUM(remaining_amount) + SUM(remaining_amount_prepack).
{% enddocs %}

{% docs purchase_order_remaining_amount_prepack %}
FOB cost for PARENT rows ONLY (row_type='PARENT').
Aggregated FOB cost of all CHILD rows belonging to this prepack parent.
PARENT rows: SUM(child_remaining_quantity * child_net_price).
All other rows: Always 0.
Use Case: Sum to get total FOB liability for prepacks.
{% enddocs %}

{% docs purchase_order_remaining_landed_cost %}
Landed cost for GENERIC and CHILD rows (row_type != 'PARENT').
Calculated as: remaining_amount + misc_charge_amount + duty_amount + commission_amount + broker_fee_amount + freight_amount.
GENERIC rows: Direct calculation from line-level conditions.
CHILD rows: FOB cost + prorated condition amounts from parent.
PARENT rows: Always 0 (use remaining_landed_cost_prepack instead).
Definition: Total cost to deliver product to destination, including all fees and duties.
{% enddocs %}

{% docs purchase_order_remaining_landed_cost_prepack %}
Landed cost for PARENT rows ONLY (row_type='PARENT').
Aggregated landed cost of all CHILD rows belonging to this prepack parent.
PARENT rows: SUM(child_fob_cost + child_condition_amounts).
All other rows: Always 0.
{% enddocs %}

{% docs purchase_order_remaining_retail_value %}
Retail value for GENERIC and CHILD rows (row_type != 'PARENT').
Calculated as: remaining_quantity * initial_price.
GENERIC/CHILD rows: Uses initial_price from T_PRICING (ZOPR condition type).
PARENT rows: Always 0 (retail value captured at child level).
Use Case: Calculate potential margin: (retail_value - landed_cost) / retail_value. Inventory valuation at retail.
{% enddocs %}

{% docs purchase_order_updated_at %}
Timestamp when this record was last updated/calculated. Set to CURRENT_TIMESTAMP at model runtime.
{% enddocs %}

{% docs purchase_order_received_quantity %}
Received quantity for GENERIC and CHILD rows (goods receipt). The number of units actually received on this specific receipt date.
Formula: GENERIC rows: SUM(EKBE.MENGE) for this BUDAT. CHILD rows: receipt_quantity * component_quantity (received prepacks on this date × units of this size per prepack).
PARENT rows: Always 0 (use received_quantity_prepack instead).
Maps to CPGRPDVBU in legacy.
{% enddocs %}
{% docs purchase_order_received_quantity_prepack %}
Received quantity for PARENT rows only (goods receipt). The number of prepacks actually received on this specific receipt date.
Formula: SUM(EKBE.MENGE) for this BUDAT per PO+line.
All other rows: Always 0.
Maps to ZPGRQTY in legacy.
{% enddocs %}
{% docs purchase_order_expected_quantity %}
Expected quantity from schedule for GENERIC and CHILD rows. The total quantity ordered/expected for the line.
Formula: For GENERIC and CHILD: total_quantity (eket.menge). For PARENT: 0.
Maps to CPGRPDVBU.
{% enddocs %}
{% docs purchase_order_expected_quantity_prepack %}
Expected prepack quantity for PARENT rows. The total prepacks ordered/expected.
Formula: For PARENT: total_quantity. All other rows: 0.
Maps to ZPGRQTY.
{% enddocs %}
{% docs purchase_order_received_amount %}
FOB cost for received quantity. GENERIC and CHILD rows only.
Formula: received_quantity * net_price.
PARENT rows: Always 0 (use received_amount_prepack instead).
{% enddocs %}
{% docs purchase_order_received_amount_prepack %}
FOB cost for PARENT rows only. Aggregated FOB cost of all CHILD rows for the received portion.
Formula: SUM(child received_quantity * child net_price).
All other rows: Always 0.
{% enddocs %}
{% docs purchase_order_goods_receipt_amount %}
Goods receipt amount (FOB). The FOB value for the received quantity.
Formula: For GENERIC and CHILD: received_quantity * net_price. For PARENT: 0.
Maps to CPGRPDVPV in legacy.
{% enddocs %}
{% docs purchase_order_goods_receipt_landed_cost %}
Landed cost for received quantity. Total cost to deliver the received portion to destination.
Formula: received_amount + misc_charge_amount + duty_amount + commission_amount + broker_fee_amount + freight_amount.
Note: Condition amounts are calculated directly from received quantity (not scaled from remaining).
Maps to ZPOGRDLV.
{% enddocs %}
{% docs purchase_order_goods_receipt_landed_cost_prepack %}
Landed cost for PARENT rows only. Aggregated landed cost of all CHILD rows for the received portion.
Formula: SUM(child goods_receipt_landed_cost).
All other rows: Always 0.
{% enddocs %}
{% docs purchase_order_received_retail_value %}
Retail value for received quantity. GENERIC and CHILD rows only.
Formula: received_quantity * initial_price. PARENT: 0.
{% enddocs %}
{% docs purchase_order_is_legacy_data %}
TRUE for rows sourced from the legacy BW GR table (stg_edw__t_po_goods_receipt, document_date < 2023-01-30),
loaded only on the first full refresh. FALSE for rows derived from EKBE via the SAP path.
Use this flag to filter or audit rows where certain columns are NULL in legacy
(e.g. net_price, price_unit, material_category, expected_quantity).
{% enddocs %}

{% docs purchase_order_document_posting_date %}
Actual goods receipt posting date from EKBE (EKBE.BUDAT). Represents the date the physical goods were received and posted in SAP.
Distinct BUDAT values per PO+line drive the receipt-event grain of goods receipt models. Maps to CALDAY in legacy.
{% enddocs %}

{% docs purchase_order_total_quantity %}
Original total quantity ordered on the purchase order line item.
{% enddocs %}

{% docs purchase_order_total_quantity_received %}
Cumulative quantity received to date for the purchase order line item.
{% enddocs %}