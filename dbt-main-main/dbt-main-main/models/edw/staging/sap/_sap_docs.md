{%docs sap_last_synced_at %}
Last synced timestamp(UTC) of SNP Glue to Snowflake table.
Known as glchangetime in source tables/views
{% enddocs %}

{% docs sap_customer_id %}
This field represents 'Customer Number - Site'.
It is a legacy SAP field storing customer store number with prefixed zeros.
It is known as kunnr or locnr in different legacy sap tables
{% enddocs %}

{% docs sap_store_number %}
Store is a numerical identifier of a physical retail store, wholesale location or a warehouse
from either of the three brands - JCrew, Factory, Madewell.

Store numbers starting with 9 and only 4 digits long are test stores.
{% enddocs %}

{% docs sap_store_total_size %}
Store Total Size which includes the additional areas not exposed to end customer.
{% enddocs %}

{% docs sap_email_address %}
Store email address
{% enddocs %}

{% docs sap_store_category %}
This field defines the Store Category.
Refer below for complete mapping:
A Store
B Distribution Center
{% enddocs %}

{% docs sap_postal_code %}
Store Postal Code
{% enddocs %}

{% docs sap_factcal_id %}
Logistics Calendar country code
{% enddocs %}

{% docs sap_purchasing_org %}
Purchase Organization
{% enddocs %}

{% docs sap_distribution_channel %}
This field defines the distribution channel code.
Refer below for complete mapping:
R3 Retail
R6 Madewell
W3 Wholesale Jcrew
F4 Factory
W6 Wholesale Madewell
W4 Wholesale Factory
I4 Factory.com
I6 Madewell.com
R5 Retail Crewcuts
I5 Internet Crewcuts
I0 Direct
F6 Factory "M"
{% enddocs %}

{% docs sap_distribution_channel_name %}
This field defines the full name/description of the corresponding distribution channel codes
Refer below for complete mapping:
R3 Retail
R6 Madewell
W3 Wholesale Jcrew
F4 Factory
W6 Wholesale Madewell
W4 Wholesale Factory
I4 Factory.com
I6 Madewell.com
R5 Retail Crewcuts
I5 Internet Crewcuts
I0 Direct
F6 Factory "M"
{% enddocs %}

{% docs sap_state %}
State name code where the store is located. The legacy name for this field is region
{% enddocs %}

{% docs sap_sales_org %}
Sales Organization Code
{% enddocs %}

{% docs sap_region_code %}
Store geo location region code
{% enddocs %}

{% docs sap_district_code %}
Store's district location code
{% enddocs %}

{% docs sap_district %}
Store's district location description
{% enddocs %}

{% docs sap_store_opened_date %}
Store's opening date
{% enddocs %}

{% docs sap_store_closed_date %}
Store's closing date
{% enddocs %}

{% docs sap_store_opened_year %}
Store's opening year, derived from field store_opened_date.
{% enddocs %}

{% docs sap_store_comp_indicator %}
Code assigned on the basis of store age by using its opening date
{% enddocs %}

{% docs sap_telephone_number %}
Store Phone Number
{% enddocs %}

{% docs sap_fax_number %}
Store Fax Number
{% enddocs %}

{% docs sap_sub_region_code %}
Store geo location sub-region code
{% enddocs %}

{% docs sap_sub_region %}
Store geo location sub-region name
{% enddocs %}

{% docs sap_store_hours_mon %}
Store operation hours - Monday
{% enddocs %}

{% docs sap_store_hours_tus %}
Store operation hours - Tuesday
{% enddocs %}

{% docs sap_store_hours_wed %}
Store operation hours - Wednesday
{% enddocs %}

{% docs sap_store_hours_thu %}
Store operation hours - Thursday
{% enddocs %}

{% docs sap_store_hours_fri %}
Store operation hours - Friday
{% enddocs %}

{% docs sap_store_hours_sat %}
Store operation hours - Saturday
{% enddocs %}

{% docs sap_store_hours_sun %}
Store operation hours - Sunday
{% enddocs %}

{% docs sap_comp_code %}
Store country company indicator
{% enddocs %}

{% docs sap_store_language %}
Store Language
{% enddocs %}

{% docs sap_layout %}
Store layout
{% enddocs %}

{% docs sap_time_zone %}
Store time zone
{% enddocs %}

{% docs sap_region %}
Store geo location region code description
{% enddocs %}

{% docs sap_plant_name %} # retire
Plant Name
{% enddocs %}

{% docs sap_sales_org_name %}
Store sales organization name
{% enddocs %}

{% docs sap_storage_location %}
Storage Location - defaults to MAIN if null in SAP
{% enddocs %}

{% docs sap_stock_type %}
The Stock Type in SAP is defined according to these rules: https://help.sap.com/docs/SUPPORT_CONTENT/bwdabc/3361384670.html
Refer below for complete mapping:
A Unrestricted
B Quality Inspection
D Blocked
H In Transit
V Others
NULL Unknown
{% enddocs %}

{% docs sap_storage_location_description %}
Store Location Description
{% enddocs %}

{% docs sap_condition_number %}
Condition Number at the header level is linked to a Condition Record in the system
Original column: knumh
{% enddocs %}

{% docs sap_unit_cost %}
cost of a material_id at a given location
{% enddocs %}

{% docs sap_is_deleted %}
SNP Glue generated flag that indicates if a record was soft deleted at the source
{% enddocs %}

{% docs sap_deletion_indicator %}
Flag that indicates if a record was soft deleted within SAP
{% enddocs %}

{% docs sap_client_id %}
In SAP, the client_id is the highest organizational level within the system, serving as a logical partition or instance of the SAP environment.
It allows multiple customers (or instances of a business) to use the same SAP system while keeping their data separate and secure.
J.Crew only uses one client_id: 200
Original Name: MANDT
{% enddocs %}

{% docs sap_plant_bwkey %}
Represents the plant where materials are valued in terms of cost & price.
Original column: BWKEY
{% enddocs %}

{% docs sap_valuation_type %}
Code used to classify the different ways in which a material can be valued (standard price v moving average price)
In combination with the plant code, you can determine how a material is valued at that specific location
Original column: BWTAR
{% enddocs %}

{% docs sap_condition_type %}
Condition Type represents a specific category of pricing.
It also helps in determining the context behind the value in condition_rate, if applicable.
Example 1: If we're talking about base price (condition_type = PR00),
then condition_rate = 50 would mean $50 price per unit.
Example 2: If we're referring to discount (condition_type = RA01), then condition_rate = 10 would mean 10% discount.

Original column: kschl
{% enddocs %}

{% docs sap_sales_uom %}
Sales unit of measure (UOM) used for selling products or services
Original column: vrkme
{% enddocs %}

{% docs sap_application_id %}
Application Details (like 'v' is for sales and distribution)
Original column: kappl
{% enddocs %}

{% docs sap_valid_from %}
Start Date for pricing
Original column: datab
{% enddocs %}

{% docs sap_valid_to %}
End Date for pricing or record validity.
Original column: datbi / prdat
{% enddocs %}

{% docs sap_generic_material_id %}
Column that shows either the generic Style SKU (PMATA) that a specific material SKU is attached to, or for prepacks, the generic Prepack SKU (GENNR).
{% enddocs %}

{% docs sap_parent_material_id %}
Column that shows the Style SKU that a specific material SKU is attached to.  
If this column is NULL, the material_id is not attached to a Style SKU.
{% enddocs %}

{% docs sap_prepack_generic_material_id %}
Column that shows the generic parent SKU that a prepack is attached to.
{% enddocs %}

{% docs sap_prepack_material_id %}
Column that shows the parent SKU that a prepack SKU is attached to.
{% enddocs %}

{% docs sap_rate %}
Rate or Condition Rate determines the rate or value of a pricing condition, such as a discount, surcharge, or freight amount.
its used in combination with condition_type field.
Example 1: If we're talking about base price (condition_type = PR00),
then rate = 50 would mean $50 price per unit.
Example 2: If we're referring to discount (condition_type = RA01), then rate = 10 would mean 10% discount.

Legacy SAP Name: KBETR
{% enddocs %}

{% docs sap_rate_unit %}
It is a field used to store the unit of the pricing amount in the pricing procedure. eg. USD, EUR etc.
Original column: konwa
{% enddocs %}

{% docs sap_sequence_number %}
Sequential Number of the condition
Original column: kopos
{% enddocs %}

{% docs sap_material_category %}
Material Category refers to a field used in pricing conditions and represents the condition record type
Refer below for complete mapping:
NULL Single material (industry)
00 Single material
01 Generic material
02 Variant
10 Sales set
11 Prepack
12 Display
20 Material group material
21 Hierarchy material
22 Group material
30 Material group reference material
Legacy SAP name: attyp
{% enddocs %}

{% docs sap_cross_channel_indicator %}
Cross-channel indicator (MVGR5 from SAP). Indicates whether the material can be sold across multiple channels.
{% enddocs %}

{% docs sap_item_net_value %}
Net value of this billing item (after discounts, no tax) (WAVWR field)
{% enddocs %}

{% docs sap_subtotal_original_price %}
Discount value, mapped from the KZWI1 field in SAP. Represents the subtotal amount after applying discounts.
{% enddocs %}

{% docs sap_material_id %}
Material number from SAP. A unique identifier for the material or product associated with the purchase/sales item.
Legacy SAP Name: matnr
{% enddocs %}

{% docs sap_style_id %}
Style ID from SAP is the generic item ID of a product without size or color speicificity.
Legacy SAP Name: satnr
{% enddocs %}

{% docs sap_sales_document_id %}
Sales document id, sourced from the VBELN field in SAP. This number uniquely identifies a sales document, such as an order, delivery or billing, in the system.
{% enddocs %}

{% docs sap_billing_document_id %}
It uniquely identifies a billing document (e.g., invoice, credit memo) for the item data.
{% enddocs %}

{% docs sap_accounting_document_id %}
Accounting document id, sourced from the BELNR field in SAP. This number uniquely identifies an accounting document in the system.
{% enddocs %}

{% docs sap_sales_line_item_number %}
Item number, sourced from the POSNR field in SAP. This number uniquely identifies an item within a sales order.
{% enddocs %}

{% docs sap_company_code %}
The company code for the SAP transaction, representing the legal entity
or organizational unit within the company structure responsible for the transaction.
Legacy SAP Name: bukrs
{% enddocs %}

{% docs sap_country %}
The country associated with the transaction, sourced from the SAP data. Indicates the geographic region of the transaction.
{% enddocs %}

{% docs sap_document_currency %}
The currency used for the transaction, specifying the monetary unit in which the invoice is denominated.
{% enddocs %}

{% docs sap_sales_organization %}
The sales organization handling the invoice, representing the business unit responsible for the sale within the company's structure. Original column: vkorg
{% enddocs %}

{% docs sap_accounting_group %}
Accounting group (KTGRM from SAP). Categorizes the material or product for accounting purposes, aiding in financial tracking and reporting.
{% enddocs %}

{% docs sap_material_description %}
Item description (SGTXT from SAP). Provides a textual description of the material or product for better identification and understanding.
{% enddocs %}

{% docs sap_material_name %}
Label Name for the Material ID combined with color code and size, separated by comma. 
Examples: 
Scoop Manchester stripe, WV5370, S 
featherweight merino crewnec, BK5198, XL 
Legacy Name: MAKTX
{% enddocs %}

{% docs sap_eanupc %}
EAN/UPC code for the material. Represents the internationally recognized barcode standard used to uniquely identify the product for tracking and sales purposes.
{% enddocs %}

{% docs sap_store_name %}
Name of the store/location in SAP
{% enddocs %}

{% docs sap_store_currency %}
Store's default currency
{% enddocs %}

{% docs sap_cost_object %}
The cost center category (Kostenstellenart) used in Controlling (CO)
{% enddocs %}

{% docs sap_route_number %}
The routing or operation sequence number used in production orders, maintenance orders, and process orders
{% enddocs %}

{% docs sap_issuing_material_id %}
The "Receiving Material" (Umaterial) in subcontracting and production processes.
It is primarily used in the Materials Management (MM) and Production Planning (PP) modules.
{% enddocs %}

{% docs sap_movement_indicator %}
KZBEW is the "Movement Indicator" (Bewegungskennzeichen) in SAP.
It is used primarily in inventory management, goods movements, and reservations within the Materials Management (MM) and Production Planning (PP) modules.
Refer below for complete mapping:
NULL Goods movement w/o reference
B Goods movement for purchase order
F Goods movement for production order
L Goods movement for delivery note
K Goods movement for kanban requirement (WM - internal only)
O Subsequent adjustment of "material-provided" consumption
W Subsequent adjustment of proportion/product unit material
{% enddocs %}

{% docs sap_movement_type %}
BWART (Bewegungsart) is the Movement Type field in SAP, which determines the type of goods movement in Inventory Management (IM) and Materials Management (MM).
It plays a crucial role in goods receipts, issues, stock transfers, and adjustments.
{% enddocs %}

{% docs sap_delivery_schedule %}
The "Customer Individual Requirement Indicator".
It is primarily used in Sales and Distribution (SD) and Production Planning (PP) to indicate customer-specific requirements for materials.
{% enddocs %}

{% docs sap_material_line_item_id %}
ZEILE is a line item number field in SAP, commonly used in document tables to uniquely identify individual line items within a document
{% enddocs %}

{% docs sap_storage_bin_id %}
LGPLA is a field in SAP that represents the "Storage Bin" (Lagerplatz).
It is used in Warehouse Management (WM) and Extended Warehouse Management (EWM) to identify the exact bin location
{% enddocs %}

{% docs sap_warehouse_number %}
LGNUM is a field in SAP that represents the Warehouse Number (Lagernummer).
It is primarily used in Warehouse Management (WM) and Extended Warehouse Management (EWM) to identify different warehouses within a company.
{% enddocs %}

{% docs sap_storage_type %}
LGTYP is a field in SAP that represents the Storage Type (Lagertyp)
{% enddocs %}

{% docs sap_issuing_store_number %}
UMWRK is a field in SAP that represents the "Receiving Plant" (Umlagerungswerk).
It is primarily used in stock transfers and inter-plant movements within Materials Management (MM) and Production Planning (PP).
{% enddocs %}

{% docs sap_vendor_id %}
LIFNR is the Vendor Number (Lieferantennummer) field in SAP. It is used in Materials Management (MM), Financial Accounting (FI),
and Supplier Relationship Management (SRM) to uniquely identify vendors or suppliers.
{% enddocs %}

{% docs sap_supplying_vendor_id %}
LLIEF is the Supplying Vendor Id field in SAP. It is used to identify the original manufacturer of a material, even if it's not the direct vendor supplying the material to your organization.
{% enddocs %}

{% docs sap_batch_number %}
CHARG is the Batch Number (Charge) field in SAP. It is used in Materials Management (MM), Warehouse Management (WM),
and Production Planning (PP) to uniquely identify batches of materials for tracking and quality control.
{% enddocs %}

{% docs sap_stock_indicator %}
KZBWS is the Special Stock Indicator (Besondere Bestandskennzeichen) in SAP. It is used in Materials Management (MM)
and Inventory Management (IM) to classify special stock types, such as consignment stock, project stock, or customer stock.
{% enddocs %}

{% docs sap_special_stock_indicator %}
SOBKZ is the Special Stock Indicator (Sonderbestandskennzeichen) in SAP. It is used in Materials Management (MM),
Production Planning (PP), and Sales & Distribution (SD) to differentiate special stock types
{% enddocs %}

{% docs sap_movement_reason %}
GRUND is the Reason for Movement (Bewegungsgrund) field in SAP.
It is used in Materials Management (MM) and Inventory Management (IM) to specify the reason for a goods movement, such as goods receipt, goods issue, or transfer postings.
{% enddocs %}

{% docs sap_debit_credit_indicator %}
SHKZG is the Debit/Credit Indicator (Soll/Haben-Kennzeichen) in SAP.
It is used in Financial Accounting (FI), Controlling (CO), and Materials Management (MM) to determine whether an amount is a debit or a credit in financial postings.
Refer below for complete mapping:
H Credit
S Debit
{% enddocs %}

{% docs sap_amount_in_local_currency %}
DMBTR is the amount in local currency in SAP.
It stores the total amount of a document or transaction in the local currency of the company, which can be used for various purposes, including accounting and reporting.
{% enddocs %}

{% docs sap_delivery_costs_in_local_currency %}
BNBTR is the delivery costs in local currency in SAP.
It represents the total value of conditions (excluding those categorized as Delivery Costs) that are added to a goods receipt for a purchase order, as captured in the Material Storage Document (MSEG).
{% enddocs %}

{% docs sap_original_retail_price %}
KBETR is the price condition rate in SAP, where the condition type (KSCHL) of the table = 'ZOPR'. We interpret as the original retail price.
{% enddocs %}

{% docs sap_ticket_price %}
KBETR is the price condition rate in SAP, where the condition type (KSCHL) of the table = 'VKP0'. We interpret as the ticket price.
{% enddocs %}

{% docs sap_value_at_sales_prices_excluding_vat %}
VKWRA is the value at sales prices excluding value-added tax in SAP.
{% enddocs %}

{% docs sap_value_at_sales_prices_including_vat %}
VKWRT is the value at sales prices including value-added tax in SAP.
{% enddocs %}

{% docs sap_business_area %}
GSBER is the Business Area (Geschäftsbereich) field in SAP.
It is used in Financial Accounting (FI) and Controlling (CO) to segment financial transactions based on organizational divisions within a company.
{% enddocs %}

{% docs sap_controlling_area %}
KOKRS is the Controlling Area (Kostenrechnungskreis) in SAP.
It is a key organizational unit in Controlling (CO) that defines the structure for cost accounting, internal reporting, and cost allocations.
{% enddocs %}

{% docs sap_cost_center %}
KOSTL is the Cost Center field in SAP. It is used in Controlling (CO) to track and manage costs and expenses within an organization.
Cost centers represent departments, business units, or functional areas responsible for costs.
{% enddocs %}

{% docs sap_profit_center %}
PRCTR is the Profit Center field in SAP. It is used in Controlling (CO) and Profit Center Accounting (EC-PCA) to track revenues, costs, and profitability at a business unit level.
{% enddocs %}

{% docs sap_purchase_document_id %}
It is used in Materials Management (MM) and Procurement (Purchasing - MM-PUR) to uniquely identify purchase orders (POs), contracts, scheduling agreements, and requisitions.
Also known as EBELN, in SAP, it is the Purchase Document Number (Einkaufsbelegnummer)
{% enddocs %}

{% docs sap_purchase_line_item_id %}
It is the identifier of Line Item of a Purchase Document in SAP and has many to one mapping with purchase_document_id
It is used in Materials Management (MM) and Purchasing (MM-PUR) to represent individual line items within a purchase order (PO), contract, or scheduling agreement.
Legacy SAP Name: EBELP
{% enddocs %}

{% docs sap_sales_order_id %}
KDAUF is the Sales Order Number (Kundenauftrag) in SAP.
It is used in Sales and Distribution (SD) and Materials Management (MM) to link purchase orders, production orders, and deliveries to a specific customer sales order.
{% enddocs %}

{% docs sap_sales_line_item_id %}
KDPOS is the Sales Order Item Number in SAP. It is used in Sales and Distribution (SD) and Materials Management (MM) to identify specific line items within a sales order (KDAUF).
It helps track materials, quantities, and costs at the item level in customer orders.
{% enddocs %}

{% docs sap_order_id %}
AUFNR is the Order Number in SAP, primarily used in Production Planning (PP), Plant Maintenance (PM), and Controlling (CO).
It represents a production order, maintenance order, internal order, or network order, depending on the business process.
{% enddocs %}

{% docs sap_wbs_element_id %}
PS_PSP_PNR is the Project System (PS) Work Breakdown Structure (WBS) Element Number in SAP.
It uniquely identifies WBS elements, which are used for planning, tracking, and controlling project-related activities in SAP Project System (PS).
{% enddocs %}

{% docs sap_gl_account_id %}
SAKTO is the General Ledger (G/L) Account Number in SAP.
It is used in Financial Accounting (FI) and Controlling (CO) to classify and track financial transactions.
{% enddocs %}

{% docs sap_promotion %}
AKTNR is the Sales Promotion Number (Action Number) in SAP. It is mainly used in Sales and Distribution (SD) for tracking promotional campaigns, discounts, and special sales actions.
{% enddocs %}

{% docs sap_base_uom %}
It represents the Base Unit of Measure (UoM) in SAP.
It is the primary unit of measurement used for material management in inventory, purchasing, sales, and production.

Legacy SAP Name: MEINS
{% enddocs %}

{% docs sap_quantity %}
It represents Quantity in SAP.
It is used in various modules such as Materials Management (MM), Sales & Distribution (SD), Production Planning (PP),
and Warehouse Management (WM) to track material movement, stock levels, and transactions.
Example: Let's say in a PO with 3 shirtboxes, each box has 10 shirts and each box is $200.
then net_price = 200, quantity = 3, price_unit = 10 and price_per_unit = 200/10 = 20.
In another PO there are just 50 shirts and net_price = 20, price_unit = 1 then quantity = 50 and price_per_unit = 20/1 = 20.

Legacy SAP Name: MENGE
{% enddocs %}

{% docs sap_currency %}
It represents the Currency Key in SAP.
It is used to define the default currency in various financial, sales, and purchasing transactions or at store level.

Legacy SAP Name: WAERS
{% enddocs %}

{% docs sap_material_document_id %}
Number of Material Document.
{% enddocs %}

{% docs sap_material_document_year %}
Material Document Year.
{% enddocs %}

{% docs sap_document_posting_date %}
Posting Date in the Document.
{% enddocs %}

{% docs sap_document_posting_year %}
Posting Year in the Document.
{% enddocs %}

{% docs sap_bill_of_material_id %}
Bill Of Material number from SAP. A unique identifier for the bill of material (BOM). A BOM is a list of parts, components and materials needed to make a product.
{% enddocs %}

{% docs sap_bill_of_material_usage %}
Bill Of Material usage code from SAP. This code allows you to create separate BOMs for different parts of the company, such as design or production.
{% enddocs %}

{% docs sap_alternative_bill_of_material %}
Alternative Bill Of Material code from SAP. This code allows you to specify different manufacturing options for BOMs, such as inhouse or outsourced.
{% enddocs %}

{% docs sap_bill_of_material_category %}
Bill Of Material (BOM) category.
{% enddocs %}

{% docs sap_bill_of_material_item_node_number %}
Bill Of Material (BOM) item node number.
{% enddocs %}

{% docs sap_bill_of_material_line_item_id %}
Bill Of Material (BOM) line item id.
{% enddocs %}

{% docs sap_component_material_id %}
Bill Of Material (BOM) component Material Id
{% enddocs %}

{% docs sap_component_quantity %}
Bill Of Material (BOM) component quantity
{% enddocs %}

{% docs sap_component_unit_of_measure %}
Bill Of Material (BOM) component unit of measure
{% enddocs %}

{% docs sap_stock_type_goods_movement_primary %}
Stock Type of Goods Movement - Primary Posting.
{% enddocs %}

{% docs sap_stock_type_goods_movement_complementary %}
Stock Type of Goods Movement - Complementary Posting.
{% enddocs %}

{% docs sap_stock_type_modification %}
Stock Type modification.
Refer below for complete mapping:
NULL Unrestricted-use stock
0 Restricted-use stock
1 Unrestricted-use stock
2 Stock in quality inspection
3 Blocked stock
L Tied empties
M Stock transfer of 'empties', on mat. basis after val. basis
W Stock transfer of 'empties', on val. basis after mat. basis
{% enddocs %}

{% docs sap_posting_string_for_quantities %}
Posting string for quantities.
{% enddocs %}

{% docs sap_item_automatically_created %}
This field is a flag that indicates if a specific material document entry was created automatically by the system, typically for stock transfers or other system-driven processes, rather than being entered manually.
Refer below for complete mapping:
NULL No automatically created item
X General automatically created item
S Component of a structured material
U Component of a structured material in stock transfer
L Standard tied 'empties' material
M Tied 'empties' in transfer (stocks on a material basis)
W Tied 'empties' in transfer (stocks on a value basis)
F Tied 'empties' (full product managed on a value basis)
{% enddocs %}

{% docs sap_is_inventory_correction %}
Flag indicating whether the Movement Type is an Inventory Correction.
{% enddocs %}

{% docs sap_is_physical_inventory %}
Flag indicating whether the Movement Type is to Physical Inventory.
{% enddocs %}

{% docs sap_is_return %}
Flag indicating whether the Movement Type is a Return.
{% enddocs %}

{% docs sap_is_reversal_movement_type %}
Flag indicating whether the Movement Type is a cancellation / reversal
{% enddocs %}

{% docs sap_is_stock_transfer %}
Flag indicating whether the Movement Type is a Stock Transfer.
{% enddocs %}

{% docs sap_material_color_code %}
Material color code.
{% enddocs %}

{% docs sap_chart_of_accounts %}
Chart of Accounts
{% enddocs %}

{% docs sap_created_at_date %}
ERSDA is a standard SAP field that represents the Creation Date of a record.
{% enddocs %}

{% docs sap_created_at %}
The creation timestamp of an SAP record.
{% enddocs %}

{% docs sap_created_by %}
Username of the user who created the record in the SAP system.
{% enddocs %}

{% docs sap_product_division %}
Product Division represents Jcrew Group's division name assigned against a product in SAP system.
Legacy Name: SPART
{% enddocs %}

{% docs sap_trade_item_id %}
EAN11 is a standard SAP field that represents the International Article Number (EAN/UPC Code), commonly known as a barcode
{% enddocs %}

{% docs sap_industry_sector %}
MBRSH is a standard SAP field that represents the Industry Sector in the Material Master.
Industry Sector Codes (Examples)
A Agricultural Industry
C Chemical Industry
M Mechanical Engineering
P Pharmaceuticals
E Electronics Industry
{% enddocs %}

{% docs sap_material_group_code %}
MATKL is a standard SAP field that represents the Material Group.
{% enddocs %}

{% docs sap_style_material_id %}
SATNR is a standard SAP field that represents the Product Hierarchy (External Number).
{% enddocs %}

{% docs sap_weight_unit %}
GEWEI is a standard SAP field that represents the Weight Unit.
Common Weight Units in SAP (GEWEI)
KG Kilograms
G Grams
LB Pounds
OZ Ounces
T Tonnes
{% enddocs %}

{% docs sap_fabric %}
Fabric Type (used for reporting in BW).
{% enddocs %}

{% docs sap_group_silhouette %}
Group_Silhouette is not a standard field in the SAP MARA (Material Master) table. However, some companies may use custom fields or extensions in MARA to store specific product classifications like silhouette groups for apparel, textiles, or fashion industries.
{% enddocs %}

{% docs sap_silhouette %}
The term "Silhouette" is not a standard field in the MARA (Material Master) table in SAP. However, it may be used in fashion, apparel,
and textile industries as a custom field or classification to define the shape or style of a product.
{% enddocs %}

{% docs sap_size %}
Characteristic Value for Main Sizes of Variants
{% enddocs %}

{% docs sap_comp_price %}
Original / Comparative price
{% enddocs %}

{% docs sap_treatment %}
Treatment - Data Element
{% enddocs %}

{% docs sap_product_development_id %}
Product Development Number
{% enddocs %}

{% docs sap_net_weight %}
Cumulative net weight of all batch split items
{% enddocs %}

{% docs sap_product_hierarchy %}
PRDHA is the Product Hierarchy field in the MARA (Material Master) table. It is used to classify products for Sales and Distribution (SD) and is an important attribute for reporting, pricing, and analytics.
{% enddocs %}

{% docs sap_procurement_rule %}
BWVOR is a field in SAP related to procurement and production planning.
{% enddocs %}

{% docs sap_season_factory %}
Factory Season
{% enddocs %}

{% docs sap_item_category_group %}
General item category group
{% enddocs %}

{% docs sap_season_code %}
Season Code helps to classify materials (articles) based on their sales season.
Legacy SAP Name: SAISO
{% enddocs %}

{% docs sap_language_key %}
SPRAS field that represents the language key used for storing language-specific text descriptions across multiple tables.
{% enddocs %}

{% docs sap_season_description %}
Season Description represents name or description against the season code.
Legacy Name: VTEXT
{% enddocs %}


{% docs sap_net_price %}
It represents the Net Price of a material in purchasing documents.
Example: Let's say in a PO with 3 shirtboxes, each box has 10 shirts and each box is $200.
then net_price = 200, quantity = 3, price_unit = 10 and price_per_unit = 200/10 = 20.
Legacy SAP Name: NETPR
{% enddocs %}

{% docs sap_document_type %}
Document Type is used to define the specific type of purchasing document.
The codes stored in this field indicate the purchase order type such as Standard, Custom, Consignment etc.
This classification helps control the document processing.
Legacy SAP Name: BSART
{% enddocs %}

{% docs sap_document_status %}
Field to indicate the release status of a purchase document.
Blank indicates No release (approval) is required or not yet started.
'0' indicates Release not yet started
'1' indicates Partially released
'2' indicates Fully released (approved)
'3' indicates Rejected
Legacy SAP Name: STATU
{% enddocs %}

{% docs sap_document_date %}
Indicates the date on which the document was created.
It is used to indicate the actual document creation date and since when the document is effective.
Legacy SAP Name: BEDAT
{% enddocs %}

{% docs sap_payment_terms_id %}
This field has codes to represent the payment terms agreed upon between the JCG
and the vendor for the purchase order. It helps answer questions on how payment will be handled
for the given purchase order like - When the payment is due, early discounts, installment etc.
Code-Description mappings - https://jcrewgroup.sharepoint.com/:x:/s/JCG-DataEngineering/EQA3obTmV4NIi_iOoe4jtnQBwToG5GSxx2Iyp5AaMvxmYg?e=MTm6cD
Legacy SAP Name: ZTERM
{% enddocs %}

{% docs sap_purchasing_group %}
Represents the individual or group assigned to oversee the execution of purchase order
related buying activities.
Legacy SAP Name: EKGRP
{% enddocs %}

{% docs sap_procurement_type %}
Procurement_type indicates how a material or product is being procured
and if the procurement is of Initial or Reorder type.
Legacy SAP Name: ANGNR
{% enddocs %}

{% docs sap_in_store_date %}
Refers to the planned date when the goods against a purchase orders are expected to arrive in store.
Legacy SAP Name: IHRAN
{% enddocs %}

{% docs sap_incoterms %}
Incoterms is a widely used shorthand for International Commercial Terms
and refers to standardized terms published by the International Chamber of Commerce (ICC)
In context of purchase order, it helps document agreed shipping terms between buyer and vendor
to answer questions like - Who handles shipping? or where the ownership transfers? etc.
Legacy SAP Name: INCO1
{% enddocs %}

{% docs sap_document_condition_number %}
This number represents the pricing condition applicable for the document.
in SAP's Pricing Process various conditions like discounts, taxes, surcharges etc.
are applied to the document based on predefined pricing agreements or conditions.
Legacy SAP Name: KNUMV
{% enddocs %}

{% docs sap_pricing_method_code %}
Refers to the code representing the pricing method or logic used for calculation
of prices and costs in purchasing documents like purchase orders.
It represents how the system calculated the price associated with the document.
Legacy SAP Name: KALSM
{% enddocs %}

{% docs sap_foreign_trade_number %}
This number is used to represent foreign trade data such as customs documents, import/export declarations etc.
Legacy SAP Name: EXNUM
{% enddocs %}

{% docs sap_document_release_indicator %}
These are Short codes used to indicate the document's current release stage.
Legacy SAP Name: frgke
{% enddocs %}

{% docs sap_season_year %}
Season year is used to classify materials (articles) based on their sales' season year.
Legacy SAP Name: SAISJ
{% enddocs %}

{% docs sap_asn_number %}
It represents the unique identifier for the Advance Shipping Note (ASN),
used to track and manage the receipt of goods in the procurement process.
It is generated by the vendor to indicate shipment processing and associated information.
Legacy SAP Name: zasn_number
{% enddocs %}

{% docs sap_document_line_status %}
It represents the current line status within a document.
Legacy SAP Name: STATU
{% enddocs %}

{% docs sap_doc_updated_at %}
Indicates the date when document was last updated
Legacy SAP Name: AEDAT
{% enddocs %}

{% docs sap_tracking_number %}
It represents a link between a purchase order item and the purchase requisition that initiated the order.
It essentially tells us which requisition (internal request for materials or services)
this particular PO item is associated with.
Legacy SAP Name: BEDNR
{% enddocs %}

{% docs sap_conversion_denominator %}
Conversion Denominator is used to scale the price to match the actual order quantity.
It is useful when the price unit and order unit are different.
When we define the price for an item in a purchase order, the price might be quoted in a different unit
than the order unit.
For example:
Price might be quoted per 100 pieces.
While ordered quantity might be in per piece or per meter/feet or per kg.
Legacy SAP Name: BPUNM
{% enddocs %}

{% docs sap_price_unit %}
Price Unit refers to the number of items that are associated with one unit of price
used in conjunction with the field net_price to define the quantity of items that one price unit applies to.
Example: Let's say in a PO with 3 shirtboxes, each box has 10 shirts and each box is $200.
then net_price = $200, quantity = 3, price_unit = 10 and price_per_unit = 200/10 = 20.
So here price unit tells us that net_price of $200 is applicable in total to all 10 items within a box.
This field is mostly useful only for pre-packed / bulk orders.
Legacy SAP Name: PEINH
{% enddocs %}

{% docs sap_header_net_value %}
Total net value of the billing document.
It includes all pricing conditions (like discounts, surcharges, etc.)
Legacy SAP Name: NETWR
{% enddocs %}

{% docs sap_effective_value %}
It is the purchase order line value represented in local currency
and is calculated by using net_value and converting it to corresponding local currency value.
Legacy SAP Name: EFFWR
{% enddocs %}

{% docs sap_delivery_indicator %}
Flag to indicate if the goods delivery is compeleted
Legacy SAP Name: ELIKZ
{% enddocs %}

{% docs sap_final_invoice_indicator %}
Flag to indicate whether all the invoices have been received for the item.
Legacy SAP Name: EREKZ
{% enddocs %}

{% docs sap_invoice_receipt_indicator %}
Flag to indicate whether an invoice has been posted for the item.
Legacy SAP Name: REPOS
{% enddocs %}

{% docs sap_account_assignment_category %}
Account assignment category indicates how the costs for that item are to be accounted for in financial accounting
Legacy SAP Name: KNTTP
{% enddocs %}

{% docs sap_shipping_instructions %}
Code to indicate how the vendor should ship or deliver the material
Legacy SAP Name: EVERS
{% enddocs %}

{% docs sap_address_number %}
Represents address number against a store or on a Purchase/Sales order
and points to an actual address in SAP table ADRC
Legacy SAP Name: ADRNR
{% enddocs %}

{% docs sap_item_shipping_method %}
This column has codes that represent a shipping method associated with the document line.
Legacy SAP Name: EXPVZ
{% enddocs %}

{% docs sap_estimated_goods_receipt_date %}
Estimated date for goods receipt
Legacy SAP Name: EST_EINDT
{% enddocs %}

{% docs sap_commodity_code %}
It is the country specific version of an internationally standardized code system
also called Harmonized System Code developed by the World Customs Organization (WCO)
It is used to classify commodities for customs, duties, tarrif and tax purposes
also used for and statistical reporting.

Legacy SAP Name: STAWN
{% enddocs %}

{% docs sap_hts_code %}
Harmonized Tariff Schedule code used in international trade / customs.
This code is used by customs authorities for duty calculation.
Legacy SAP Name: WSTAW
{% enddocs %}


{% docs sap_material_origin_country %}
It represents the country of origin for materials in the associated document.
Legacy SAP Name: HERKL
{% enddocs %}

{% docs sap_secondary_vendor_id%}
Refers to secondary vendor or forwarding agent associated with a document.
Legacy SAP Name: LIFN2
{% enddocs %}

{% docs sap_schedule_line_number%}
This field is used to uniquely identify each schedule line for a purchase order item of a purchase document.
Legacy SAP Name: etenr
{% enddocs %}

{% docs sap_expected_delivery_date%}
It's the expected delivery date for a particular schedule line of a purchase order item.
Example if we're buying total 100 shirts which are expected on two different dates say 04/29 and 04/30
in 2 batches of quantitites 40 and 60 respectively then two different schedule lines
with quantity 40 and 60 will have their eindt as 04/29 and 04/30 respectively.

Legacy SAP Name: eindt
{% enddocs %}

{% docs sap_quantity_received%}
Quantity received (Quantity incoming) against a schedule line.
Legacy SAP Name: wemng
{% enddocs %}

{% docs sap_quantity_issued %}
Quantity Issued (Quantity outgoing) to internal department like cost center, store etc.
Legacy SAP Name: wamng
{% enddocs %}

{% docs sap_foreign_trade_item_number %}
This field is used as a sequential item number for export/import documents.
It uniquely identifies an item within an export/import document (like a customs declaration or export license)
Legacy SAP Name: expos
{% enddocs %}

{% docs sap_goods_receipt_indicator %}
This field is used to indicate receipt of goods.
Legacy SAP Name: wepos
{% enddocs %}

{% docs sap_invoice_verified_indicator %}
This field is used to indicate where invoice posted after goods receipt is verified
Legacy SAP Name: webre
{% enddocs %}

{% docs sap_material_type %}
MTART is a standard field used to classify material types in the material master data.
Below are the common values:-

FERT Finished Product
ROH Raw Material
HALB Semi-finished Product
HIBE Operating Supplies
VERP Packaging Material
NLAG Non-stock Material
{% enddocs %}

{% docs sap_markdown_status %}
Markdown status is a field in MVKE that determines the price status of a specific material.

- PP = promo price
- CP = full price
- IM = initial markdown
- FM = further markdown  
  {% enddocs %}

{% docs sap_markdown_status_code %}
Markdown status code is a column derived from markdown status used in reporting

- M = markdown
- F = full price
- P = promo price
  {% enddocs %}

{% docs sap_pricing_reference_material_id %}
Reference material_id (often a generic_id aka style_id) used to set the price for an individual material_id
{% enddocs %}

{% docs sap_hierarchy_id %}
HIER_ID refers to the Hierarchy ID associated with material groups (product hierarchies).
HIER_ID allows SAP to manage multiple hierarchy versions or structures (e.g., seasonal, regional, or brand-specific hierarchies).
{% enddocs %}

{% docs sap_hierarchy_node %}
HIER_ID and NODE to map each SKU (material) to a product hierarchy node.
These nodes are part of a structured product hierarchy used for assortment planning, listing, reporting, and category management.
{% enddocs %}
{% docs sap_domain_name %}
This field is used to store Domain name that owns the fixed value.
{% enddocs %}

{% docs sap_repository_object_status %}
AS4LOCAL is a system field used internally to manage and differentiate between original and copied
(or transported) entries during development and transport of SAP objects.
{% enddocs %}

{% docs sap_gross_weight %}
BRGEW holds the gross weight of a material per base unit
{% enddocs %}

{% docs sap_source_of_supply %}
BWSCL defines how the source of supply is determined in purchasing.
{% enddocs %}

{% docs sap_extended_size %}
extended_size is likely a custom field. Often used in industries like apparel, footwear, or retail, where size extensions (e.g., "XL Tall", "Medium Petite") are relevant.
{% enddocs %}

{% docs sap_price_band_category %}
PLGTP is not a standard SAP field, but it is commonly used in retail, fashion, or consumer goods industries as a custom attribute for reporting, pricing, or product segmentation.
{% enddocs %}

{% docs sap_is_basic %}
Boolean Flag to describe if the material is categorized as basic or not in SAP.
{% enddocs %}

{% docs sap_purchasing_document_category %}
BSTYP is identifying the category of the purchasing document (e.g., PO, contract, RFQ).
Determines how the system processes the document.
Possible values:
A Request for quotation
B Purchase requisition
F Purchase order
I Info record
K Contract
L Scheduling agreement
Q Service entry sheet
W Source list
{% enddocs %}

{% docs sap_domain_value_key %}
VALPOS is commonly used in SAP classification and variant configuration contexts,
particularly within tables related to characteristics and characteristic values.
{% enddocs %}

{% docs sap_entry_version %}
AS4VERS is a technical system field used in SAP tables related to the Data Dictionary (DDIC)
and is primarily associated with version control of dictionary objects like domains, data elements, and texts.
{% enddocs %}

{% docs sap_value_description %}
DDTEXT is a widely used field in SAP tables that stores descriptive text, often as a label or display name for domain values, fields,
or other technical elements in the SAP Data Dictionary (DDIC).
{% enddocs %}

{% docs sap_internal_class_id %}
CLINT is a key technical field in the SAP Classification System, particularly in the KLAH table.
{% enddocs %}

{% docs sap_class_id %}
The CLASS field in SAP is a public identifier for a class in the SAP Classification System,
used for categorizing objects like materials, equipment, customers, etc.
{% enddocs %}

{% docs sap_class_type %}
KLART stands for Class Type in the SAP Classification System.
It is a key field used to distinguish types of classification objects, such as materials, equipment, batches, etc.
{% enddocs %}

{% docs sap_class_status %}
STATU is a field commonly used in SAP to indicate the status of an object, transaction, or process.
The meaning of STATU varies slightly depending on the table and module where it is used, but generally,
it represents a code for processing or business status.
{% enddocs %}

{% docs sap_material_group_description %}
WGBEZ is a text field in SAP used to store the description of a material group
{% enddocs %}

{% docs sap_material_type_description %}
MTBEZ in T134T is the field that holds the short text/description of the transaction code.
{% enddocs %}

{% docs sap_language_specific_value %}
DOMVALUE_L in DD07T is the field that holds the Values for Domains: Single Value / Upper Limit.
{% enddocs %}

{% docs sap_exchange_rate_non_us_currency %}
Indicator for non-USD currency exchange rate.
{% enddocs %}

{% docs sap_transaction_number %}
transaction_number
{% enddocs %}

{% docs sap_demand_store %}
The store where the demand for the product originated.
{% enddocs %}

{% docs sap_billing_item_id %}
The identifier for the billing item within the document.
{% enddocs %}

{% docs sap_sales_document_type %}
The type of sales document, indicating the nature of the transaction.
{% enddocs %}

{% docs sap_sales_in_cost_value %}
The cost value of the sales transaction, adjusted for returns.
{% enddocs %}

{% docs sap_mbew_pk %}
PK generated for MBEW table from the client_id, plant, material_id, and valuation_type
{% enddocs %}

{% docs sap_fiscal_period %}
Represents the fiscal period (i.e. month) that the pricing record is valid for
{% enddocs %}

{% docs sap_fiscal_year %}
Represents the fiscal year the pricing record is valid for
{% enddocs %}

{% docs sap_sales_at_retail_value %}
The retail value of the sales transaction, adjusted for returns.
{% enddocs %}

{% docs sap_zgeneric %}
A generic identifier derived from the material ID.
{% enddocs %}

{% docs sap_fulfillment_location %}
The location where the order is fulfilled.
{% enddocs %}

{% docs sap_sales_document_item_number %}
The item number within the sales document.
{% enddocs %}

{% docs sap_pos_number %}
The point of sale number associated with the transaction.
{% enddocs %}

{% docs sap_direct_return_store %}
The store designated for direct returns.
{% enddocs %}

{% docs sap_subtotal_retail_price %}
The Retail subtotal price extracted
{% enddocs %}

{% docs sap_distribution_channel_sold_from %}
The date from which the material was sold in the distribution channel
{% enddocs %}

{% docs sap_distribution_channel_sold_until %}
The date until which the material was sold in the distribution channel
{% enddocs %}

{% docs sap_characteristic_position %}
KLPOS: Position of characteristic. Indicates the position/order of the characteristic within the class.
{% enddocs %}

{% docs sap_characteristic_name %}
KSCHL: Characteristic name. The technical name of the characteristic in the class.
{% enddocs %}

{% docs sap_characteristic_value %}
KSCHG: Characteristic value. The value assigned to the characteristic for the class instance.
{% enddocs %}

{% docs sap_color_id %}
COLOR: Characteristic value. The value assigned to the characteristic for the class instance.
{% enddocs %}

{% docs sap_color_code %}
CODE: Characteristic value. The value assigned to the characteristic for the class instance.
{% enddocs %}

{% docs sap_color_name %}
Name/Description against the color code.
Legacy Name: CODE_DESC
{% enddocs %}

{% docs sap_order_date %}
Purchase order date (BSTDK from SAP)
{% enddocs %}

{% docs sap_sold_to_order_number %}
Standard customer PO number for the sales order. Sometimes used for web order references.
{% enddocs %}

{% docs sap_calendar_day %}
"The calendar date associated with the invoice."
{% enddocs %}

{% docs sap_reference_document_number %}
The reference document number associated with the invoice.
{% enddocs %}

{% docs sap_billing_type_code %}
The type of billing document, such as invoice or credit memo.
{% enddocs %}

{% docs sap_intermediate_pk %}
A unique surrogate key for the sales transaction record.
{% enddocs %}

{% docs sap_order_line_key %}
Unique key created for each order line, used for deduplication.
{% enddocs %}

{% docs sap_order_quantity %}
Quantity ordered for the sales document item
{% enddocs %}

{% docs sap_promised_date %}
The Promised delivery date
{% enddocs %}

{% docs sap_billing_item_number %}
Item number within the billing document
{% enddocs %}

{% docs sap_ship_to_order_number %}
PO number that order ships to
{% enddocs %}

{% docs sap_blue_martini_po %}
Blue Martini order number. This comes from the legacy Blue Martini system and will not be filled in for newer records
{% enddocs %}

{% docs sap_subtotal_discount_price_1 %}
Subtotal Discount Price 1
{% enddocs %}

{% docs sap_subtotal_discount_price_2 %}
Subtotal Discount Price 2
{% enddocs %}

{% docs sap_billing_date %}
Date of the billing document, related to invoicing
{% enddocs %}

{% docs sap_parent_line_item_id %}
Parent purchase order line item ID. Set to NULL when value is '00000'.
Used to identify hierarchical PO structures such as prepacks and BOMs
{% enddocs %}

{% docs sap_exchange_rate_pk %}
Primary key. A surrogate key based on exchange ratetype, exchange rate date, source currency, target currency
{% enddocs %}

{% docs sap_exchange_rate_type %}
Exchange Rate Type. Common Values 'M':Average Market Rate, 'P':Planning Specific Rate. We Store only M rate type for PBI Reports
{% enddocs %}

{% docs sap_vendor_name %}
Primary name field for the vendor/supplier.
Legacy SAP Name: NAME1
{% enddocs %}

{% docs sap_vendor_type_code %}
Vendor account group code. Categorizes vendors as domestic, foreign, service-only, contract-based, intercompany, or supplier.
Legacy SAP Name: KTOKK
{% enddocs %}

{% docs sap_street %}
Physical street name for the address.
Legacy SAP Name: STREET
{% enddocs %}

{% docs sap_city %}
City where the address is located.
Legacy SAP Name: CITY1
{% enddocs %}

{% docs sap_country_code %}
ISO country code for the address location.
Legacy SAP Name: COUNTRY
{% enddocs %}

{% docs sap_is_vendor_blocked %}
TRUE when vendor is blocked for posting, FALSE otherwise.
Legacy SAP Name: SPERR
{% enddocs %}

{% docs sap_price_uom %}
Unit of measure used for price maintenance (e.g., EA, KG, L). May differ from material base UOM.
Legacy SAP Name: BPRME
{% enddocs %}

{% docs sap_vendor_key %}
Surrogate key for vendor dimension. MD5 hash generated from vendor_id (LIFNR) for use as primary key in dimensional models.
{% enddocs %}

{% docs sap_product_key %}
Surrogate key for product dimension. MD5 hash generated from material_id (MATNR) for use as primary key in dimensional models related to product.
{% enddocs %}

{% docs sap_vendor_material_key %}
Surrogate key for vendor-material bridge. MD5 hash generated from agreement_record_id (INFNR), purchasing_org (EKORG), and material_id (MATNR).
{% enddocs %}

{% docs sap_agreement_record_id %}
Identifier to uniquely identify a vendor-org purchase agreement record in SAP: an agreement with a vendor
for a specific material and purchase price for a defined period. In EDW staging this field is modeled as agreement_record_id.
Legacy SAP Name: INFNR
{% enddocs %}

{% docs sap_posting_date %}
The date the POS transaction was posted in SAP.
Used as the primary date column for POS-sourced pipelines (T_SALES_PAYMENT, T_SALES retail).
Legacy SAP Name: SPTAG
{% enddocs %}

{% docs sap_receipt_number %}
POS receipt number identifying a unique receipt within a store + register + date combination.
Legacy SAP Name: BONNR
{% enddocs %}

{% docs sap_pos_register_number %}
POS register / terminal code identifying the physical register where the transaction was processed.
Legacy SAP Name: KASNR
{% enddocs %}

{% docs sap_transaction_type_code %}
Business transaction type code classifying the nature of a POS transaction.
Key values at J.Crew: ZN11=Sale, ZN12=Return, ZN26=Exchange-Out, ZN27=Exchange-In.
Critical for distinguishing sales vs returns when aggregating quantities and amounts.
Legacy SAP Name: KVORG
{% enddocs %}

{% docs sap_physical_inventory_document_id %}
IBLNR is the Physical Inventory Document number in SAP. It uniquely identifies a physical
inventory (stocktake) document within Inventory Management (MM-IM), together with the
fiscal year (GJAHR).
{% enddocs %}

{% docs sap_physical_inventory_document_year %}
GJAHR is the fiscal year of the physical inventory document in SAP. Combined with
physical_inventory_document_id (IBLNR), it forms part of the unique key for a physical
inventory document.
{% enddocs %}

{% docs sap_physical_inventory_line_item_id %}
ZEILI is the line/item number within a physical inventory document in SAP. It uniquely
identifies one material/batch/valuation-type being counted within a given physical
inventory document.
{% enddocs %}

{% docs sap_count_date %}
ZLDAT is the date of the last physical inventory count in SAP (ISEG). It determines the
posting period in which count results and any resulting inventory difference must be posted.
{% enddocs %}

{% docs sap_book_quantity %}
BUCHM is the book quantity immediately prior to count in SAP (ISEG). It represents the
system's on-hand quantity for the material at the time the physical inventory document was
created, before the count was entered.
{% enddocs %}

{% docs sap_counted_quantity %}
ERFMG is the quantity in the unit of entry for the physical inventory in SAP (ISEG). It
represents what was actually counted/entered for the material during the stocktake, as
opposed to the book_quantity the system expected.
{% enddocs %}

{% docs sap_book_value_at_cost %}
WRTBM is the value of the book quantity in SAP (ISEG) — the cost-basis valuation of
book_quantity (BUCHM) immediately prior to count.
{% enddocs %}

{% docs sap_count_value_at_cost %}
WRTZL is the value of the physical inventory count in SAP (ISEG) — the cost-basis
valuation of counted_quantity (ERFMG), the count-side counterpart to book_value_at_cost.
{% enddocs %}

{% docs sap_book_value_at_retail %}
BUCHW is the book value based on sales prices at time of count in SAP (ISEG) — the
sales-price valuation of book_quantity (BUCHM), the book-side counterpart to
value_at_sales_prices_excluding_vat (VKWRA).
{% enddocs %}

{% docs sap_country_key %}
SAP country key (LAND1) from T005/T005T. Master-data primary key for the country dimension.
{% enddocs %}

{% docs sap_country_description %}
English country name from SAP T005T (LANDX). Standard 15-character country text.
{% enddocs %}

{% docs sap_purchasing_document_type_description %}
English purchasing document type description from SAP T161T (BATXT).
{% enddocs %}

{% docs sap_incoterm_code %}
Incoterms part 1 code from SAP TINC/TINCT (INCO1).
{% enddocs %}

{% docs sap_incoterm_description %}
English Incoterms description from SAP TINCT (BEZEI).
{% enddocs %}

{% docs sap_release_indicator_code %}
Purchasing-document release indicator from SAP T16FB/T16FE (FRGKE).
{% enddocs %}

{% docs sap_release_indicator_description %}
English description of the purchasing-document release indicator from SAP T16FE (FRGET).
{% enddocs %}

{% docs sap_purchasing_group_description %}
Purchasing group description from SAP T024 (EKNAM). Lives on the check table; there is no separate text table.
{% enddocs %}

{% docs sap_mode_of_transport_code %}
Mode of transport for foreign trade from SAP T618/T618T (EXPVZ). Same SAP field as item_shipping_method on purchasing documents.
{% enddocs %}

{% docs sap_mode_of_transport_description %}
English mode-of-transport description from SAP T618T (BEZEI).
{% enddocs %}

{% docs sap_shipping_instruction_code %}
Purchasing shipping-instructions code from SAP T027A/T027B (EVERS).
{% enddocs %}

{% docs sap_shipping_instruction_description %}
English shipping-instructions text from SAP T027B (EVTXT).
{% enddocs %}

