{% docs zebra_outbound__product_brand %}
Store product brand for Zebra store feed. Derived from distribution_channel via
get_distribution_channel_brand then get_brand (JCREW, FACTORY or MADEWELL).
{% enddocs %}

{% docs zebra_outbound__full_address %}
Composed address from store_street_name, city, state and postal_code (space-separated). Returns NULL if all components are blank or null.
{% enddocs %}
