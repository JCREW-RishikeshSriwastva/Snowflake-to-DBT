/* Below columns are new in the file and not in legacy t_str_map:
Confirmed from reporting team to give priority to store_attribute_list
COLLAB_STORES
DRESS_GROUP
ES_CURBSIDE_PICK_UP_OPEN_DATE_
MARKET
MEN_S_LEVEL_BALANCE_OF_DEPTS
MEN_S_LEVEL_DENIM
MEN_S_LEVEL_FW
MEN_S_SPECIALTY
PROMO_HOLDOUT_GROUP
SHORTS_GROUP
TEMP_CLOSURE_DATE
TEMP_RE_OPEN_DATE
TEST_GROUP
TOTAL_SQ_FT
W_CASH_TOP
W_DENIM_LEVEL

store_statics: store_type_code - used by Tim in 1 model but doesn't do anything
store_type - used in several of Tim's models
client_type_code - used in several of Tim's models
client_type - used in several of Tim's models
store_level, store_level_code

 zsloc_typ used as location_type_id in PBI is not in store_attributes_list, so removing
as Confirmed from reporting team to give priority to store_attribute_list fields

*/

{{
    config(
        materialized="table"
    )
}}

WITH source as(
    SELECT * FROM {{ source('src_sharepoint_mpa', 'store_attribute_list') }}
),

renamed as(
    SELECT
        TO_VARCHAR(store_number) as store_number,
        exp_fw_bags,
        womens_suiting,
        es_curbside_pick_up_open_date,
        temp_closure_date,
        store_kids_level AS store_level_kids,
        womens_outerwear,
        womens_swim,
        store_concept,
        w_cash_top,
        mw_luxe,
        store_mall_type,
        w_sf AS women_store_size,
        men_s_specialty AS mens_specialty,
        shorts_group,
        mens_suiting,
        mall_rank,
        promo_holdout_group,
        covid_re_open_date AS covid_reopen_date,
        m_sf AS men_store_size,
        m_cash_top,
        cc_uniform,
        w_denim_level AS womens_denim_level,
        covid_close_date,
        total_level,
        store_lattitude AS latitude,
        store_longitude AS longitude,
        test_group,
        men_s_level_balance_of_depts AS mens_level_balance_of_depts,
        resort,
        store AS store_name,
        store_m_level AS store_level_men,
        temp_re_open_date AS temp_reopen_date,
        collab_stores,
        --store_street_name,not needed as already getting from SAP's adrc. to plan SAP match-back in future
        store_w_level AS store_level_women,
        monogram,
        dress_group,
        segment_traffic,
        cc_sf AS children_store_size,
        UPPER(CASE WHEN UPPER(comp_noncomp) = 'NONCOMP' THEN 'NON-COMP' ELSE comp_noncomp END) AS comp_noncomp,
        men_s_level_fw AS mens_level_fw,
        segment_fashion,
        men_s_level_denim AS mens_denim_level,
        assortment_change,
        fty_sister_store AS fa_sister_store,
        jcrew_sister_store AS jc_sister_store,
        market,
        mw_sister_store,
        mw_sneaker_shop, 
        plus,
        UPPER(climate_q_1) AS climate_q1,
        SUBSTR(climate_q1,1,1) AS climate_q1_code,
        UPPER(climate_q_2) AS climate_q2,
        SUBSTR(climate_q2,1,1) AS climate_q2_code,
        UPPER(climate_q_3) AS climate_q3,
        SUBSTR(climate_q3,1,1) as climate_q3_code,
        UPPER(climate_q_4) AS climate_q4,
        SUBSTR(climate_q4,1,1) as climate_q4_code,
        total_selling_sf AS store_selling_size,
        NULLIF(TRIM(md_transfer_store), '') AS markdown_transfer_store,
        _fivetran_synced AS last_synced_at,
        current_timestamp() AS updated_at

from source
)
select * from renamed
