{% docs pricing__channel_pricing_key %}
Surrogate key created by hashing the sales_organization, distribution_channel, material_id, and condition_type together.
This identifies unique pricing entities at the channel level. 
To see the change of price over time, you can use the channel_pricing_key and look at the various valid_from, valid_to records.

A single channel_pricing_key contains many store_pricing_keys.
{% enddocs %}

{% docs pricing__material_type %}
Column that labels whether the material_id of the row is:
- a style SKU (5 digits long)
- an attatched_sku, a material_id that has a corresponding style SKU
- a detatched_sku, a material_id that has no corresponding style SKU and exists as a standalone item for pricing purposes
{% enddocs %}

{% docs pricing__price_type %}
Column that displays where the source data came from. Available combinations are:
  - Channel.style_derived
  - Channel.attatched_sku
  - Channel.detatched_sku
  - Store.style_derived
  - Store.attatched_sku
  - Store.detatched_sku
If the price type starts with Channel, the row originates from SAP's A073 table. Values that start with store originate from A071.
{% enddocs %}

{% docs pricing__hierarchy_id %}
Column used internally within the DBT dag to use a window function based on the price_type.
{% enddocs %}

{% docs pricing__snapshot_key %}
Surrogate key identifying each distinct A905+KONP pricing entity for snapshot tracking.
Generated from material_id, sales_organization, condition_number, valid_from, and valid_to.
Used as the unique_key in snapshot_sap__initial_pricing to detect when SAP modifies prices
in-place (KBETR overwrite), changes date ranges, or reuses condition numbers across records.
Not surfaced in dim_initial_pricing - snapshot audit use only.
{% enddocs %}

{% docs pricing__is_sku %}
TRUE when the material_id on this pricing row is a SKU (has a parent style in MARA hierarchy).
Derived as: style_material_id != material_id, where style_material_id is COALESCE(mara.SATNR, material_id).
FALSE for style-level materials (top of product hierarchy) and materials with no MARA record
(treated as styles by default).
{% enddocs %}

{% docs pricing__style_material_id %}
The parent style material_id for this pricing row.
For style-level rows, equals material_id (self-referencing): SAP leaves SATNR blank for
styles, so COALESCE(mara.style_material_id, a905.material_id) self-populates with the
material_id itself.
For SKU rows (is_sku = TRUE), holds the parent style's material_id.
Always non-null. Equivalent to RT_CONFMAT in legacy T_PRICING.
Use as a fallback when a consumer has a SKU-level fact and needs to locate the parent
style's price after the SKU's specific price has expired.
Original SAP field: SATNR in MARA.
{% enddocs %}
