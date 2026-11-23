{#-
    Junk-dimension key convention used by every marketing stored procedure:
      ABS(TO_NUMBER(HASH(IFNULL(TO_VARCHAR(c1),'') || '|' || IFNULL(TO_VARCHAR(c2),'') ... || '<trailing>')))
    trailing: literal appended after the last column ('|' for most keys, '' for product / payment /
    geography keys, 'MW' for the Madewell loyalty key). Values must match the legacy keys exactly (BI joins on them).
-#}
{% macro legacy_hash_key(columns, trailing='|') -%}
    abs(to_number(hash(
        {%- for c in columns %}
        ifnull(to_varchar({{ c }}), ''){% if not loop.last %} || '|' ||{% endif %}
        {%- endfor %}
        {%- if trailing %} || '{{ trailing }}'{% endif %}
    )))
{%- endmacro %}


{#- 18-attribute product key shared by dim_marketing_product, the transaction facts and the GA4 facts. -#}
{% macro product_hash_key(product, category, parent_product_expr) -%}
    {{ legacy_hash_key([
        parent_product_expr,
        product ~ '.c_construction',
        product ~ '.c_label',
        "case when " ~ product ~ ".c_marketplaceflag = 'T' then 'Yes' else 'No' end",
        product ~ '.c_merchfit',
        product ~ '.c_occasion',
        product ~ '.c_pattern',
        product ~ '.c_priceposition',
        product ~ '.brandname',
        product ~ '.description',
        product ~ '.c_sustainability',
        product ~ '.color',
        product ~ '.imageurl',
        category ~ '.level1name',
        category ~ '.level2name',
        category ~ '.level3name',
        category ~ '.level4name',
        category ~ '.level5name'
    ], trailing='') }}
{%- endmacro %}
