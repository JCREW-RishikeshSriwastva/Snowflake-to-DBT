{% docs sharepoint_forecast_revised_pk %}
Primary key for revised forecast tables. Made from the date & distribution channel
{% enddocs %}

{% docs sharepoint_forecast_date %}
Date on which the forecast for a distribution channel applies in YYYY-MM-DD format
{% enddocs %}

{% docs sharepoint_version %}
Version of the forecast
{% enddocs %}

{% docs sharepoint_distribution_channel %}
Distribution channel for the forecast
{% enddocs %}

{% docs sharepoint_day_break %}
Expected amount to be generated in this channel for the day
{% enddocs %}

{% docs sharepoint_updated_at %}
current timestamp to know when the row inserted into the table
{% enddocs %}

{% docs sharepoint_created_at %}
current timestamp captured the first time this row's key was inserted into the table. This value is preserved on subsequent incremental runs even if the row is later updated.
{% enddocs %}

{% docs sharepoint_store_forecast_date %}
The store_forecast_date field is used to record the date for which forecasted data 
(e.g., sales, inventory, demand) is generated or applicable in the context of a specific store.
{% enddocs %}

{% docs sharepoint_store_number %}
Store number is a numeric identifier of a physical retail store location for which we're forecasting the plan & budget
{% enddocs %}

{% docs sharepoint_ip_ss %}
IP_SS could be a code used to organize or categorize files, such as documents for Invoice Processing or Sales Support
{% enddocs %}

{% docs sharepoint_amount %}
amount taken for the store
{% enddocs %}

{% docs sharepoint_currency %}
define the currency
{% enddocs %}

{% docs sharepoint_update_ts %}
current timestamp to know when the data inserted into table
{% enddocs %}

{% docs sharepoint_latitude %}
Latitude value of the store, to be used alongwith longitude for complete store geo location
{% enddocs %}

{% docs sharepoint_longitude %}
Longitude value of the store, to be used alongwith latitude for complete store geo location
{% enddocs %}

{% docs sharepoint_climate_q1_code %}
Code for store area climate during quarter 1. Legacy name for this field in t_store - zscli_typ
{% enddocs %}

{% docs sharepoint_climate_q2_code %}
Code for store area climate during quarter 2. Legacy name for this field in t_store - zclimate2
{% enddocs %}

{% docs sharepoint_climate_q3_code %}
Code for store area climate during quarter 3. Legacy name for this field in t_store - zclimate3
{% enddocs %}

{% docs sharepoint_climate_q4_code %}
Code for store area climate during quarter 4. Legacy name for this field in t_store - zclimate4
{% enddocs %}

{% docs sharepoint_climate_q1 %}
Store area climate during quarter 1 - Legacy Field - zindict7
{% enddocs %}

{% docs sharepoint_climate_q2 %}
Store area climate during quarter 2 - Legacy Field - zclimate2_t
{% enddocs %}

{% docs sharepoint_climate_q3 %}
Store area climate during quarter 3.
{% enddocs %}

{% docs sharepoint_climate_q4 %}
Store area climate during quarter 4
{% enddocs %}

{% docs sharepoint_store_selling_size %}
Store Size represented in square foot is the summed up value 
of the square footage area of men, women and kid sections respectively.
It does not include the storage/extra areas.
This is different from store total size which also includes the storage/extra areas
not exposed to the end-customer.
{% enddocs %}

{% docs sharepoint_es_curbside_pick_up_open_date %}
This field, if populated, mentions the date when curbside pickup option was opened by the store for customers.
{% enddocs %}

{% docs sharepoint_womens_suiting %}
Field to identify if a store has women suiting.
{% enddocs %}

{% docs sharepoint_temp_closure_date %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_store_level_kids %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_womens_outerwear %}
Field to identify if a store sells women outerwear.
{% enddocs %}

{% docs sharepoint_womens_swim %}
Field to identify if a store sells women swimwear.
{% enddocs %}

{% docs sharepoint_store_concept %}
Field to identify if the store is an outlet or a value center
{% enddocs %}

{% docs sharepoint_w_cash_top %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_markdown_transfer_store %}
Indicates that markdown inventory at this store can be transferred to another store.
Example value: TRANSFER OUT. Inbound column: md_transfer_store.
{% enddocs %}

{% docs sharepoint_shorts_group %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_mall_rank %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_promo_holdout_group %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_m_cash_top %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_cc_uniform %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_total_level %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_test_group %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_mens_level_balance_of_depts %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_resort %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_store_level_men %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_stemp_re_open_date %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_collab_stores %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_store_level_women %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_dress_group %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_segment_traffic %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_comp_noncomp %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_mens_level_fw %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_segment_fashion %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_assortment_change %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_fa_sister_store %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_jc_sister_store %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_market %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_mw_sister_store %}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_mw_luxe %}
Field to identify if the madewell store qualifies as Luxury store
{% enddocs %}

{% docs sharepoint_store_mall_type %}
Field to define the type of store
{% enddocs %}

{% docs sharepoint_women_store_size %}
Square Foot Size of the women's section of the store
{% enddocs %}

{% docs sharepoint_men_store_size %}
Square Foot Size of the men's section of the store
{% enddocs %}

{% docs sharepoint_children_store_size %}
Square Foot Size of the children's section of the store
{% enddocs %}

{% docs sharepoint_mens_specialty %}
Field to indicate if the store has men's specialty clothing
{% enddocs %}

{% docs sharepoint_mens_suiting %}
Field to indicate if the store has men's suiting
{% enddocs %}

{% docs sharepoint_covid_reopen_date %}
Date of store's reopening after closure due to the pandemic covid-19
{% enddocs %}

{% docs sharepoint_covid_close_date %}
Date of store closing due to the pandemic covid-19
{% enddocs %}

{% docs sharepoint_mens_denim_level %}
Field that represents the type of Men's denim clothing sold by the store
{% enddocs %}

{% docs sharepoint_womens_denim_level %}
Field that represents the type of women's denim clothing sold by the store
{% enddocs %}

{% docs sharepoint_store_name %}
Name of the Store or the place where store is located
{% enddocs %}

{% docs sharepoint_monogram %}
Indicates if the store supports monogramming of the products
{% enddocs %}

{% docs sharepoint_exp_fw_bags%}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_temp_reopen_date%}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_mw_sneaker_shop%}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_plus%}
TBA - Response awaited from biz
{% enddocs %}

{% docs sharepoint_store_plan_date %}
The store plan date represents a planned or scheduled timestamp stored in the database to track specific events or activities in the system
{% enddocs %}

{% docs sharepoint_currency_type %}
The currency that the amount is denominated in
{% enddocs %}

{% docs sharepoint_store_event_date %}
The store event date represents a date stored in the database to track self-reported store events
{% enddocs %}

{% docs sharepoint_store_event_sales %}
Event sales in double format
{% enddocs %}

{% docs sharepoint_store_event_type %}
Event type in string format
{% enddocs %}

{% docs sharepoint_store_appointment_type %}
Appointment type in string format
{% enddocs %}

{% docs sharepoint_store_appointment_date %}
The store appointment date represents a date stored in the database to track self-reported store events
{% enddocs %}

{% docs sharepoint_store_recap_type %}
Recap type in string format
{% enddocs %}

{% docs sharepoint_store_appointment_sales %}
Appointment sales in double format
{% enddocs %}

{% docs sharepoint_channel_forecast_pk %}
Surrogate key that uniquely identifies rows based on: distribution_channel, date_day, version
{% enddocs %}

{% docs sharepoint_distribution_channel_text %}
Name of the distribution channel
{% enddocs %}

{% docs sharepoint_style_id %}
Style identifier from SharePoint MPA product files. Aligns to legacy t_product cm_cdt1 / basestyle in product feeds. Used in brand_collaboration (style-color grain) and marketplace_styles (style grain).
{% enddocs %}

{% docs sharepoint_color_id %}
Color identifier at style-color grain from SharePoint MPA brand collaboration.
{% enddocs %}

{% docs sharepoint_collaboration %}
Collaboration brand or partner associated with the style-color
{% enddocs %}

{% docs sharepoint_label %}
Marketplace or collaboration brand label for the style. Used as the preferred Zebra product label when present.
{% enddocs %}

{% docs sharepoint_brand_id %}
Brand identifier code (01=J.Crew, 02=Factory, 03=Madewell). Joins to brand_code in dim_product.
{% enddocs %}

{% docs sharepoint_season_id %}
SAP season code key (e.g. DEC, SEP2, SU1). Joins to season_code in dim_product.
{% enddocs %}

{% docs sharepoint_fashion_bucket %}
Fashion bucket classification for the brand and season (e.g. Fashion, Seasonal Basic, Quarterly Basic, Collection, Other).
{% enddocs %}

{% docs sharepoint_fashion_basic %}
Fashion vs Basics indicator for the brand and season sourced from SharePoint MPA. Values: Fashion, Basic.
{% enddocs %}

{% docs sharepoint_season_halves %}
Season half grouping (e.g. Spring, Fall, Other). Carried through to Zebra feed as season_halves.
{% enddocs %}

{% docs sharepoint_season_quarters %}
Season quarter grouping (e.g. Spring, Summer, Fall, Holiday, Other). Carried through to Zebra feed as season_quarters.
{% enddocs %}

{% docs sharepoint_life_weeks %}
Number of weeks a product is expected to be on sale for this brand and season.
{% enddocs %}

{% docs sharepoint_class_id %}
Merchandise class identifier used to look up Good / Better / Best ITP tiers. Joins to class / class_id on dim_product.
{% enddocs %}

{% docs sharepoint_good_min %}
Minimum ITP for the Good price position tier for this class.
{% enddocs %}

{% docs sharepoint_good_max %}
Maximum ITP for the Good price position tier for this class.
{% enddocs %}

{% docs sharepoint_better_min %}
Minimum ITP for the Better price position tier for this class.
{% enddocs %}

{% docs sharepoint_better_max %}
Maximum ITP for the Better price position tier for this class.
{% enddocs %}

{% docs sharepoint_best_min %}
Minimum ITP for the Best price position tier for this class.
{% enddocs %}

{% docs sharepoint_best_max %}
Maximum ITP for the Best price position tier for this class.
{% enddocs %}

{% docs sharepoint_price_point %}
Price point label for the brand and ITP range (SharePoint MPA).
{% enddocs %}

{% docs sharepoint_min_price_point %}
Minimum ITP for this brand price point range.
{% enddocs %}

{% docs sharepoint_max_price_point %}
Maximum ITP for this brand price point range.
{% enddocs %}
