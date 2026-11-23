{% docs int_ga4_item_key %}
Unique identifier for each item-event combination, generated from event_key, variant_code, and style_id.
{% enddocs %}

{% docs int_ga4_affiliation %}
Store or affiliation associated with the item (cleaned from GA4 default values)
{% enddocs %}

{% docs int_ga4_coupon %}
Coupon code associated with the item (used for deduplication priority)
{% enddocs %}

{% docs int_ga4_creative_name %}
Name of the creative/promotion associated with the item
{% enddocs %}

{% docs int_ga4_creative_slot %}
Position/slot of the creative/promotion
{% enddocs %}

{% docs int_ga4_style_id %}
Product style identifier (mapped from item_id, cleaned from GA4 default values)
{% enddocs %}

{% docs int_ga4_item_category %}
Primary category of the item
{% enddocs %}

{% docs int_ga4_item_category2 %}
Secondary category of the item
{% enddocs %}

{% docs int_ga4_item_category3 %}
Tertiary category of the item
{% enddocs %}

{% docs int_ga4_item_category4 %}
Fourth-level category of the item
{% enddocs %}

{% docs int_ga4_item_category5 %}
Fifth-level category of the item
{% enddocs %}

{% docs int_ga4_variant_code %}
Product variant identifier extracted from item_params (used in item_key generation)
{% enddocs %}

{% docs int_ga4_size_name %}
Product size extracted from item_params
{% enddocs %}

{% docs int_ga4_color_id %}
Product color code extracted from item_params
{% enddocs %}

{% docs int_ga4_color_name %}
Product color name extracted from item_params
{% enddocs %}