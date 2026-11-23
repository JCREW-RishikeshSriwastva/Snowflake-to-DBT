{% docs pricing__store_pricing_key %}
Surrogate key created by hashing the sales_organization, distribution_channel, material_id, condition_type, and store_number together.
This identifies unique pricing entities at the store level.
To see the change of price over time at a store, you can use a store_pricing_key and look at the various valid_from, valid_to combinations.

A store_pricing_key relates to a single channel_pricing_key.
{% enddocs %}

{% docs pricing__initial_price_key %}
Surrogate key for dim_initial_pricing. Generated from material_id, sales_organization, and valid_from.
Represents one distinct initial pricing period per style or SKU per sales organization.
Note: this dimension has multiple rows per material (one per pricing period), so fact tables should
join using a date range condition (transaction_date BETWEEN valid_from AND valid_to) rather than
joining directly on this key.
{% enddocs %}

{% docs pricing__initial_price_entity_key %}
Entity-level surrogate key generated from material_id and sales_organization only (no date component).
Use this key to identify the entire price series for a given material + sales org across all date ranges.
Consumers can join on this entity key and then apply their own date selection logic via WHERE clauses
on valid_from/valid_to or is_latest_current_price. This avoids the constraint of matching exact
valid_from dates that initial_price_key requires.
{% enddocs %}

{% docs pricing__is_latest_current_price %}
TRUE when today's date falls within the valid_from to valid_to range inclusive.
Derived as: valid_from <= CURRENT_DATE() AND valid_to >= CURRENT_DATE().
Intended for current-state lookups only, such as reporting the active price today for a style.
Do not use for historical fact stamping - use a date range join on valid_from and valid_to
instead to ensure historical accuracy across all transaction dates.
{% enddocs %}
