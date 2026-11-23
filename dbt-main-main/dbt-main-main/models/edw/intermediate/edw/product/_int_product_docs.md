{% docs product_generic_id %}
Derived generic identifier that resolves to: material_id for SKUs (01), style_material_id for styles (02), prepack_generic_material_id for prepacks (11). Used for aggregation and rollup logic.
{% enddocs %}

{% docs product_generic_id_name %}
Label Name/Description for the derived field - generic id. Provides style-level description without color or size specificity.
{% enddocs %}

{% docs product_size_code %}
Normalized code for size. Legacy name: zsizekey_t
{% enddocs %}

{% docs product_division %}
Highest merchandise hierarchy level (1st digit of material_group_code). G/J/A/L/H=JCrew, B/C/D/E=Factory, P/S/I/M=Madewell.
{% enddocs %}

{% docs product_division_name %}
Text description for merchandise division from SAP classification system (SWOR/KLAH).
{% enddocs %}

{% docs product_line %}
Merchandise line level (first 3 digits of material_group_code). Groups related departments within a division.
{% enddocs %}

{% docs product_line_name %}
Text description for merchandise line from SAP classification system (SWOR/KLAH).
{% enddocs %}

{% docs product_department %}
Merchandise department level (first 5 digits of material_group_code). Primary merchandising organizational unit.
{% enddocs %}

{% docs product_department_name %}
Text description for merchandise department from SAP classification system (SWOR/KLAH).
{% enddocs %}

{% docs product_total_department %}
Total department code (positions 4-5 of material_group_code). Cross-brand aggregation level.
{% enddocs %}

{% docs product_total_department_name %}
Text description / Label name for total department from seed table (total_department.csv).
{% enddocs %}

{% docs product_class %}
Merchandise class level (first 7 digits of material_group_code). Groups related subclasses.
{% enddocs %}

{% docs product_class_name %}
Text description for merchandise class from SAP classification system (SWOR/KLAH).
{% enddocs %}

{% docs product_subclass %}
Merchandise subclass level (full 9 digits of material_group_code). Most granular SAP hierarchy level.
{% enddocs %}

{% docs product_subclass_name %}
Text description for merchandise subclass from SAP classification system (SWOR/KLAH).
{% enddocs %}

{% docs product_division_group %}
Division grouping code from mapping seed table. Groups multiple divisions for reporting purposes.
{% enddocs %}

{% docs product_division_group_name %}
Division group description. User-friendly group label name.
{% enddocs %}

{% docs product_season_year_code %}
Concatenated  year + season code (e.g. 2020FEB) Composite season identifier for reporting.
{% enddocs %}

{% docs product_fashion_basic_indicator %}
Fashion vs Basics classification from master seed table (season_group_conversion). Indicates broad product lifecycle category. Maps to SAP field RT_SEASON_ZSEASONGP. Values include 'Fashion' and 'Basic'.
{% enddocs %}

{% docs product_fashion_pyramid %}
Fashion pyramid tier from master seed table (season_group_conversion). Indicates replenishment and planning tier. Values include 'FASHION BASIC', 'CORE BASIC', 'FASHION'.
{% enddocs %}

{% docs product_brand_code %}
Derived brand code based on division: 01=JCREW, 02=FACTORY, 03=MADEWELL, 00=Unknown. Standardized brand identifier.
{% enddocs %}

{% docs product_material_category_name %}
Indicates the structural category of a material based on how it is defined, packed or grouped within the merchandise hierarchy.
{% enddocs %}

{% docs product_brand_name %}
Brand name text (JCREW, FACTORY, MADEWELL). Human-readable brand label.
{% enddocs %}

{% docs product_map_coverage_note %}
MAP attributes are at style+color level, duplicated across all SKU sizes. Multiple SKUs (different sizes) of same style+color share identical MAP values.
{% enddocs %}

{% docs product_is_direct_exclusive_style %}
Determines if the style is 'direct' exclusive
{% enddocs %}

