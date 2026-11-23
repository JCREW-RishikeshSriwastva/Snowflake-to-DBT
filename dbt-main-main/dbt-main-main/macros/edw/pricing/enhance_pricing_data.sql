{% macro enhance_a_table(table_name, is_style) %}

    {% if not table_name %}
        {{ exceptions.raise_compiler_error(table_name ~ " is required but was no provided.") }}
    {% endif %}

    {{ table_name }}_enhanced AS (
        SELECT
            {{ table_name }}.client_id,
            {{ table_name }}.application_id,
            {{ table_name }}.sales_organization,
            {{ table_name }}.distribution_channel,
            {%- if table_name == 'a071' -%}
                {{ table_name }}.store_number,
            {%- endif -%}
            {{ table_name }}.material_id,
            mvke.pricing_reference_material_id,
            mvke.material_type,
            {{ table_name }}.condition_number,
            {{ table_name }}.condition_type,
            {{ table_name }}.sales_uom,
            {{ table_name }}.valid_from,
            {{ table_name }}.valid_to,    
        FROM {{ table_name }} 
        LEFT JOIN mvke_enhanced mvke 
            ON {{ table_name }}.client_id = mvke.client_id
                AND {{ table_name }}.sales_organization = mvke.sales_organization
                AND {{ table_name }}.distribution_channel = mvke.distribution_channel
                AND {{ table_name }}.material_id = mvke.material_id
        {% if is_style == true %}
            WHERE material_type = 'STYLE_SKU'
        {% else %}
            WHERE material_type <> 'STYLE_SKU'
        {% endif %}

    ),
{% endmacro %}

{% macro create_pricing_hierarchy_id() %}
CASE price_type
    WHEN 'STORE.STYLE_DERIVED' THEN 1
    WHEN 'STORE.ATTACHED_SKU' THEN 2
    WHEN 'STORE.DETATCHED_SKU' THEN 3
    WHEN 'CHANNEL.STYLE_DERIVED' THEN 4
    WHEN 'CHANNEL.ATTACHED_SKU' THEN 5
    WHEN 'CHANNEL.DETATCHED_SKU' THEN 6
    ELSE NULL
END as hierarchy_id
{% endmacro %}