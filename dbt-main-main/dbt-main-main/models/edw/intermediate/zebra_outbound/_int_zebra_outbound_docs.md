{% docs zebra_outbound__brand %}
Brand name derived from the distribution channel code. One of JCREW, MADEWELL or FACTORY.
{% enddocs %}

{% docs zebra_outbound__channel %}
Sales channel derived from the distribution channel code. One of DIRECT, RETAIL or WHOLESALE.
{% enddocs %}

{% docs zebra_outbound__markdown_reg_sales %}
Human-readable label for the markdown status. 'Markdown' when markdown_status is 'M', 'Regular' otherwise.
{% enddocs %}

{% docs zebra_outbound__base_style_id %}
Base style identifier temporarily sourced from cm_cdt1 in the legacy t_product table.
Represents the style-level grouping above generic and color.
{% enddocs %}

{% docs zebra_outbound__net_sales_amount %}
Sum of sales_at_retail_value for all transactions in the group. Represents total retail sales amount net of returns.
{% enddocs %}

{% docs zebra_outbound__net_sales_units %}
Sum of sales_quantity_in_sales_unit for all transactions in the group. Represents total units sold net of returns.
{% enddocs %}

{% docs zebra_outbound__net_sales_cost %}
Sum of sales_in_cost_value for all transactions in the group. Represents total cost of goods sold net of returns.
{% enddocs %}

{% docs zebra_outbound__ship_sales_units %}
Sum of sales_quantity_in_sales_unit for non-return transactions only (is_return = false).
Gross units sold before returns are netted off.
{% enddocs %}

{% docs zebra_outbound__ship_sales_amount %}
Sum of sales_at_retail_value for non-return transactions only (is_return = false).
Gross retail sales amount before returns are netted off.
{% enddocs %}

{% docs zebra_outbound__return_units %}
Sum of sales_quantity_in_sales_unit for return transactions only (is_return = true, sourced from
ZRETFLG = 'X' in t_sales). Carries the sign convention of the source, so return quantities are negative
and ship_sales_units + return_units = net_sales_units.
{% enddocs %}

{% docs zebra_outbound__return_amount %}
Sum of sales_at_retail_value for return transactions only (is_return = true, sourced from
ZRETFLG = 'X' in t_sales). Carries the sign convention of the source, so return amounts are negative
and ship_sales_amount + return_amount = net_sales_amount.
{% enddocs %}

{% docs zebra_outbound__net_auc %}
Average unit cost calculated at the base_style_id + color_code + channel grain across the full 7-day delta window in the file,
then stamped to every row of that base_style_id + color_code + channel combination.
All rows (across dates, stores, generic_id) for the same style, color and channel carry the same net_auc value.
Computed as: total cost / total units at base_style_id + color_code + channel grain within the batch.
{% enddocs %}

{% docs zebra_outbound__current_price %}
Represent the Sold-at price per unit for the product at the time of transaction. Sourced from ZSLDPRC in t_sales. Normalised to per-unit before aggregation using DIV0NULL(sold_at_price, sales_quantity_in_sales_unit) to handle cases where ZSLDPRC is stored as the total line price rather than per-unit price for multi-quantity transactions. ANY_VALUE is then applied on the normalised value.
{% enddocs %}

{% docs zebra_outbound__updated_at %}
Timestamp (America/New_York) of when this row was last processed and merged by dbt.
Used by the downstream SFTP extraction job to identify rows that belong to the current day's outbound file.
{% enddocs %}

{% docs zebra_outbound__base_style_color_id %}
Concatenation of base_style_id and color_code used as a Zebra-level row identifier. Naming follows the codebase pattern of style_color_id (e.g. dim_item_jc). Formerly basestyle_id_color_id / base_style_id_color_code.
{% enddocs %}

{% docs zebra_outbound__style_color_image %}
CDN image URL constructed from brand_code, basestyle_id and color_code. Pattern differs by brand: J.Crew and Factory use the jcrew.com s7-img-facade path; Madewell uses the madewell.com images path. NULL when brand_code is not mapped to 01, 02 or 03.
{% enddocs %}

{% docs zebra_outbound__price_position %}
Good / Better / Best price tier derived from stg_sharepoint__price_position. Matched on merchandise class and COALESCE(initial_ticket_price, 0) falling between the tier min and max bounds. NULL when no matching tier exists for the class or ITP.
{% enddocs %}

{% docs zebra_outbound__first_md_date_direct %}
Earliest markdown valid_from date across direct distribution channels (I0, M1, M4, I4, M6, I6) where markdown_status = 'M'. Rolled up from material grain to feed grain via stg_edw__t_product.
{% enddocs %}

{% docs zebra_outbound__last_md_date_direct %}
Most recent markdown valid_from date across direct distribution channels (I0, M1, M4, I4, M6, I6) where markdown_status = 'M'. Rolled up from material grain to feed grain via stg_edw__t_product.
{% enddocs %}

{% docs zebra_outbound__first_md_date_retail %}
Earliest markdown valid_from date across retail distribution channels (R3, F4, R6) where markdown_status = 'M'. Rolled up from material grain to feed grain via stg_edw__t_product.
{% enddocs %}

{% docs zebra_outbound__last_md_date_retail %}
Most recent markdown valid_from date across retail distribution channels (R3, F4, R6) where markdown_status = 'M'. Rolled up from material grain to feed grain via stg_edw__t_product.
{% enddocs %}

{% docs zebra_outbound__direct_start_week %}
First week number the style-color is planned to go live in the direct channel. Sourced from stg_o9__outbound_linebuild_stylecolor_qtr, aggregated to MAX across planning periods.
{% enddocs %}

{% docs zebra_outbound__direct_end_week %}
Last week number the style-color is planned to be active in the direct channel. Sourced from stg_o9__outbound_linebuild_stylecolor_qtr, aggregated to MAX across planning periods.
{% enddocs %}

{% docs zebra_outbound__stores_start_week %}
First week number the style-color is planned to go live in retail stores. Sourced from stg_o9__outbound_linebuild_stylecolor_qtr, aggregated to MAX across planning periods.
{% enddocs %}

{% docs zebra_outbound__stores_end_week %}
Last week number the style-color is planned to be active in retail stores. Sourced from stg_o9__outbound_linebuild_stylecolor_qtr, aggregated to MAX across planning periods.
{% enddocs %}

{% docs zebra_outbound__new_repeat %}
New or repeat indicator from stg_edw__t_product. Denotes whether the style-color is a new introduction or a carryover from a prior season. Aggregated to MAX at the feed grain.
{% enddocs %}

{% docs zebra_outbound__technical_desc_line_5 %}
Technical description line 5 from dim_product (dp.technical_desc_line_5). NA, N/A, N.A, N?A, N/C and '1' variants are normalized to NULL. Aggregated to MAX at the generic + color grain before cleaning.
{% enddocs %}

{% docs zebra_outbound__base_style_description %}
Style-level description. COALESCE(dim_product.base_style_description, text before first comma of stg_sap__makt.material_name) joined on basestyle.
{% enddocs %}

{% docs zebra_outbound__description %}
Style-level description. Same COALESCE as base_style_description.
{% enddocs %}

{% docs zebra_outbound__label %}
Brand or collaboration label. COALESCE(stg_sharepoint__marketplace_styles.label, dim_product.label). MPA covers marketplace and collab brands; dim_product covers standard labels.
{% enddocs %}

{% docs zebra_outbound__created_at_date %}
Latest created_at_date across SKUs at this generic + color grain, formatted as YYYY-MM-DD. MAX chosen for legacy parity.
{% enddocs %}
