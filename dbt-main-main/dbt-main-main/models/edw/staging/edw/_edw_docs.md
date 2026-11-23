{% docs edw_dayforce %}
Dayforce analytics table sourced from SAP ECC/BW, containing fiscal, sales, and organizational data.
{% enddocs %}

{% docs edw_plant %}
The plant number in the Enterprise Data Warehouse and t_store table is a numerical identifier
of a physical retail store, wholesale location or a warehouse from all three brands - JCrew, Factory, Madewell.
{% enddocs %}

{% docs edw_store_type_code %}
Store Type Code. The legacy name for this field - zstr_typ
{% enddocs %}

{% docs edw_store_type %}
Store Type
{% enddocs %}

{% docs edw_latitude %}
Latitude value of the store, to be used alongwith longitude for complete store geo location
{% enddocs %}

{% docs edw_longitude %}
Longitude value of the store, to be used alongwith latitude for complete store geo location
{% enddocs %}

{% docs edw__commission_associate_number %}
The sales associate number who helped customer in the store/on-call to make the purchase
{% enddocs %}

{% docs edw_client_type %}
Client Type Code Description. Legacy name for this field in t_store - zclttype_t
{% enddocs %}

{% docs edw_client_type_code %}
Client Type Code. Legacy name for this field in t_store - zclttype
{% enddocs %}

{% docs edw_store_level %}
Store's level code description. Legacy Field - zindict7_t
{% enddocs %}

{% docs edw_store_level_code %}
Store's level code - Legacy Field - zindict7
{% enddocs %}

{% docs edw__calday %}
Calendar day in YYYYMMDD format, representing the transaction or reporting date
{% enddocs %}

{% docs edw__rt_salesno %}
Retail sales order number, linking to a transaction.
{% enddocs %}

{% docs edw__zpcd_xrf %}
Cross-reference identifier for the punch data
{% enddocs %}

{% docs edw__zsch_hsh %}
Hash value for the schedule
{% enddocs %}

{% docs edw__zsch_mhsh %}
Hash value for the schedule meal
{% enddocs %}

{% docs edw__zefname %}
Employee first name
{% enddocs %}

{% docs edw__zelname %}
Employee last name
{% enddocs %}

{% docs edw__zpch_sft %}
Period type for the shift, for ex: SHIFT | MEAL | TRANSFER | BREAK
{% enddocs %}

{% docs edw__zpch_dst %}
Start date of the punch
{% enddocs %}

{% docs edw__zpch_tst %}
Start time of the punch
{% enddocs %}

{% docs edw__zpch_ded %}
End date of the punch
{% enddocs %}

{% docs edw__zpch_ted %}
End time of the punch
{% enddocs %}

{% docs edw__zpch_hsh %}
Punch hash value
{% enddocs %}

{% docs edw__ztrn_time %}
Transaction time. 
REM: It actually contains only date component
{% enddocs %}

{% docs edw__t_sales_payment %}
Sales payments
{% enddocs %}

{% docs edw__base_uom %}
Base Unit of Measure ??
{% enddocs %}

{% docs edw__rt_salhour %}
Retail Sale Hour ??
{% enddocs %}

{% docs edw__rt_posproc %}
Retail Point of Sale Process ??
{% enddocs %}

{% docs edw__rt_salspit%}
Retail Sale Split ??
{% enddocs %}

{% docs edw__curtype %}
Currency Type
{% enddocs %}

{% docs edw__rt_salreba %}
Retail Sale Rebate ??
{% enddocs %}

{% docs edw__rt_nosalre %}
Retail No Sale Reason ??
{% enddocs %}

{% docs edw__calendar_day %}
The calendar date associated with the record.
{% enddocs %}

{% docs edw__class_type %}
The classification type of the sales transaction.  
{% enddocs %}

{% docs edw__document_currency %}
The currency used for the record.
{% enddocs %}

{% docs edw__distribution_channel %}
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

{% docs edw__material_id %}
The material or product involved in the sales transaction. 
{% enddocs %}

{% docs edw__store_number %}
Store is a numerical identifier of a physical retail store, wholesale location or a warehouse from either of the three brands - JCrew, Factory, Madewell.
{% enddocs %}

{% docs edw__return_reason_code %}
Reason for return associated with the demand.  
{% enddocs %}

{% docs edw__transaction_number %}
The unique transaction number for the record.
{% enddocs %}

{% docs edw__pos_number %}
The point of sale number associated with the record.
{% enddocs %}

{% docs edw__season_code %}
The retail season during which the sales transaction occurred.  
{% enddocs %}

{% docs edw__season_year %}
The retail season year for the sales transaction.  
{% enddocs %}

{% docs edw__sales_organization %}
The sales organization handling the invoice, representing the business unit responsible for the sale within the company's structure.
{% enddocs %}

{% docs edw__order_date %}
The date on which the order was created.
{% enddocs %}

{% docs edw__order_id %}
The purchase order number associated with the sales transaction. 
{% enddocs %}

{% docs edw__is_discount %}
Indicates if the demand record is associated with a discount.
{% enddocs %}

{% docs edw__demand_store %}
The store where the demand for the product originated.
{% enddocs %}

{% docs edw__is_direct_return %}
Flag indicating if the transaction is a direct return
{% enddocs %}

{% docs edw__direct_return_store %}
The store designated for direct returns.
{% enddocs %}

{% docs edw__is_employee_discounted %}
Indicates if the record is associated with an employee discount.
{% enddocs %}

{% docs edw__is_enterprise %}
Flag indicating if the transaction is associated with an enterprise account
{% enddocs %}

{% docs edw__fulfillment_location %}
The location where the order is fulfilled.
{% enddocs %}

{% docs edw__order_origin %}
The origin of the sales order.  
{% enddocs %}

{% docs edw__order_header_id %}
A unique identifier for the sales order header. 
{% enddocs %}

{% docs edw__order_line_item_id %}
A unique identifier for the sales order line. 
{% enddocs %}

{% docs edw__pickup_store %}
The store associated with the sales transaction.  
{% enddocs %}

{% docs edw__ship_date %}
The order shipment date for the demand record.
{% enddocs %}


{% docs edw__status_code %}
The status code for the demand record, indicating its current processing state.
{% enddocs %}

{% docs edw__initial_ticket_price %}
Listed price of the product in demand.  
{% enddocs %}

{% docs edw__updated_at %}
The timestamp when the demand record was last updated.
{% enddocs %}

{% docs edw__article_status %}
The distribution-chain-specific article status: 'CP' = current price, 'FM' = further markdown, 'IM' = immediate markdown
{% enddocs %}

{% docs edw__net_price %}
The net price of the sales transaction.  
{% enddocs %}

{% docs edw__sales_in_cost_value %}
The cost value of the sales transaction, adjusted for returns.
{% enddocs %}

{% docs edw__discount_value %}
The discount value applied to the record.
{% enddocs %}

{% docs edw__sales_quantity_in_sales_unit %}
The sales quantity in the sales unit for the record.
{% enddocs %}

{% docs edw__sales_at_retail_value %}
The retail value of the sales transaction, adjusted for returns.
{% enddocs %}

{% docs edw__exchange_rate_non_us_currency %}
Indicator for non-USD currency exchange rate.
{% enddocs %}

{% docs edw__other_discounts %}
Other discounts applied to the record.
{% enddocs %}

{% docs edw__sales_value_original_price %}
The original price value for the sales transaction.
{% enddocs %}

{% docs edw__overwrite_amount %}
The amount that overwrites the original value in the record.
{% enddocs %}

{% docs edw__sold_at_price %}
The price at which the product was sold.
{% enddocs %}

{% docs edw__virtual_retail_price %}
The virtual retail price for the record.
{% enddocs %}

{% docs edw__type_code %}
Type code
{% enddocs %}

{% docs edw__employee_number %}
SAP employee identification number. Used to identify employees within SAP systems and for associate discount program.
{% enddocs %}

{% docs edw__physical_origin_id %}
TBD
{% enddocs %}

{% docs edw__is_promo %}
Flag to determine if record material is on promo
{% enddocs %}

{% docs edw__valid_from %}
Date from which the pricing record is valid from, inclusive of the date
{% enddocs %}

{% docs edw__valid_to %}
Date from which the pricing record is valid to, inclusive of the date
{% enddocs %}

{% docs edw__condition_type %}
Condition Type represents a specific category of pricing.
It also helps in determining the context behind the value in condition_rate, if applicable.
Example 1: If we're talking about base price (condition_type = PR00),
then condition_rate = 50 would mean $50 price per unit.
Example 2: If we're referring to discount (condition_type = RA01), then condition_rate = 10 would mean 10% discount.

Original column: kschl
{% enddocs %}

{% docs edw__currency %}
Currency code of record
{% enddocs %}

{% docs edw__amount %}
Price amount of the record. Currency is determined by the currency column.
{% enddocs %}

{% docs edw__markdown_status_code %}
Markdown status code is a column derived from markdown status used in reporting

- M = markdown
- F = full price
- P = promo price
{% enddocs %}

{% docs edw__pricing_reference_material_id %}
Reference material_id (often a generic_id aka style_id) used to set the price for an individual material_id
{% enddocs %}

{% docs edw__style_material_id %}
SATNR is a standard SAP field that represents the Product Hierarchy (External Number).
{% enddocs %}

{% docs edw__material_category %}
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

{% docs edw__generic_material_id %}
Column that shows either the generic Style SKU (PMATA) that a specific material SKU is attached to, or for prepacks, the generic Prepack SKU (GENNR).
{% enddocs %}

{% docs edw__material_type %}
MTART is a standard field used to classify material types in the material master data.
Below are the common values:-

FERT Finished Product
ROH Raw Material
HALB Semi-finished Product
HIBE Operating Supplies
VERP Packaging Material
NLAG Non-stock Material
{% enddocs %}

{% docs edw__material_size_key %}
Product field key for material size
{% enddocs %}

{% docs edw__is_return %}
Is the record a return
{% enddocs %}

{% docs edw__is_ship %}
Is the record supposed to ship
{% enddocs %}

{% docs edw__is_ship_to_store %}
Does the record ship to a store
{% enddocs %}

{% docs edw__transaction_key_client_id %}
transaction_key_client_id
{% enddocs %}

{% docs edw__dc_specific_article_status %}
dc_specific_article_status
{% enddocs %}

{% docs edw__update_ts%}
The timestamp of when the record was updated.
{% enddocs %}

{% docs edw__markdown_status %}
The markdown status: 'F' = full price, 'M' = markdown price
{% enddocs %}

{% docs edw_material_id %}
SKU Identifier of a unique style, color and size
{% enddocs %}

{% docs edw_extended_size %}
Extended sizing classification for products. SAP source field `_BIC_ZEXT_SIZE`. Contains internal codes (e.g. `000000`). Prefer `extended_size_name` for human-readable values.
{% enddocs %}

{% docs edw_extended_size_name %}
Human-readable extended sizing name for products. SAP source field `ZC_ATTR02`. Examples: `Petite`, `Tall`, `Base`, `Mw-Plus`, `Big & Tall`. Use this column in preference to `extended_size` for display and downstream feeds.
{% enddocs %}

{% docs edw_size_key %}
Size codes like XS, S, M, L, XL etc
{% enddocs %}


{% docs edw_price_point %}
Price point category or tier for the product.
{% enddocs %}

{% docs edw_silhouette %}
Overall shape and fit profile of the garment (e.g., slim, relaxed, fitted)
{% enddocs %}

{% docs edw_stretch %}
Stretch characteristics of the fabric.
{% enddocs %}

{% docs edw_waist_size %}
Waist style or positioning for bottoms (e.g., high-waist, mid-rise, low-rise)
{% enddocs %}

{% docs edw_web_occasion %}
Occasion category for web merchandising (e.g., work, casual, formal)
{% enddocs %}

{% docs edw_occasion %}
General occasion or use case for the product.
{% enddocs %}

{% docs edw_body_length %}
Length measurement category for tops and dresses.
{% enddocs %}

{% docs edw_construction %}
Construction method or technique used in garment manufacturing
{% enddocs %}

{% docs edw_hem %}
Hem style and finish for bottoms and dresses.
{% enddocs %}

{% docs edw_neckline_rise %}
Neckline style and rise for tops.
{% enddocs %}

{% docs edw_customer %}
Target customer segment or demographic for the product
{% enddocs %}

{% docs edw_detail %}
Special design details or embellishments on the product
{% enddocs %}

{% docs edw_dignity %}
Product dignity or formality level classification
{% enddocs %}

{% docs edw_is_basic %}
Boolean flag indicating if the product is a basic/core item (true) or fashion/trend item (false)
{% enddocs %}

{% docs edw_fabric_specific %}
Specific fabric type or material composition details
{% enddocs %}

{% docs edw_longevity %}
Expected longevity or durability classification of the product
{% enddocs %}

{% docs edw_pattern %}
Pattern or print design of the fabric (e.g., solid, stripe, floral)
{% enddocs %}

{% docs edw_big_idea %}
Strategic big idea or theme associated with the product for merchandising
{% enddocs %}

{% docs edw_custom_group %}
MAP planning custom group assigned to this style-color. Groups related styles for merchandising and planning purposes. Value meaning varies by brand and division. Sourced from stg_edw__t_map_attributes_period using period selection logic (current → earliest future → latest past).
{% enddocs %}

{% docs edw_custom_attribute_1 %}
User-defined MAP planning attribute slot 1. Value meaning varies by brand and division. Sourced from stg_edw__t_map_attributes_period at the selected period.
{% enddocs %}

{% docs edw_custom_attribute_2 %}
User-defined MAP planning attribute slot 2. Value meaning varies by brand and division. Sourced from stg_edw__t_map_attributes_period at the selected period.
{% enddocs %}

{% docs edw_custom_attribute_3 %}
User-defined MAP planning attribute slot 3. Value meaning varies by brand and division. Sourced from stg_edw__t_map_attributes_period at the selected period.
{% enddocs %}

{% docs edw_custom_attribute_4 %}
User-defined MAP planning attribute slot 4. Value meaning varies by brand and division. Sourced from stg_edw__t_map_attributes_period at the selected period.
{% enddocs %}

{% docs edw_marketing_strategy %}
Marketing strategy assigned to this style-color in MAP. Sourced from stg_edw__t_map_attributes_period at the selected period.
{% enddocs %}

{% docs edw_lifestyle_assortment %}
Lifestyle assortment classification from MAP. Sourced from stg_edw__t_map_attributes_period at the selected period.
{% enddocs %}

{% docs edw_climate_assortment_change %}
Climate assortment change indicator from MAP. Sourced from stg_edw__t_map_attributes_period at the selected period.
{% enddocs %}

{% docs edw_style_key %}
MAP planning style key representing the core design blueprint of a garment. Used as the style-level identifier in MAP quarterly planning tables.
{% enddocs %}

{% docs edw_color_key %}
MAP planning color key representing a unique color variant of a product style. Used alongside edw_style_key in MAP quarterly planning tables.
{% enddocs %}

{% docs edw_direct_rollout_code %}
Code indicating direct rollout strategy or distribution method
{% enddocs %}

{% docs edw_retail_rollout_code %}
Code indicating retail rollout strategy or distribution method
{% enddocs %}

{% docs edw_initial_ticket_price_canada %}
Initial ticket price for the Canada market. Validate currency denomination (CAD or USD). Original SAP column: ZK_CAITP
{% enddocs %}

{% docs edw_color_family %}
Color family classification for merchandising and inventory.
{% enddocs %}

{% docs edw_fashion_bucket %}
Fashion bucket or style category for trend classification and buying strategy
{% enddocs %}

{% docs edw_fashion_basic_indicator %}
Fashion vs basics classification from SAP season attributes. Original SAP column: RT_SEASON_ZSEASONGP
{% enddocs %}

{% docs edw_fashion_pyramid %}
Fashion pyramid tier from SAP season attributes. Original SAP column: RT_SEASON_ZFSHPYMD
{% enddocs %}

{% docs edw_style_id_name %}
Human-readable name for the style id. Also known as style description in legacy tables
{% enddocs %}

{% docs edw_updated_at %}
Timestamp of when the record was last updated in the source table.
{% enddocs %}

{% docs edw__client_id_micros_direct %}
Customer identifier from the Macros/POS system
{% enddocs %}
