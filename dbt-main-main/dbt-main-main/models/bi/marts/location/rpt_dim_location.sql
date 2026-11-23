{{
  config(
    materialized = "table",
    persist_docs={"columns": true}
  )
}}


-- this model filters down locations to just those locations needed in reporting (PBI)
-- by checking which locations actually have facts related to them (that we use in PBI)
-- and eliminates any locations that have blank brands/distribution channels
-- do not want to bring in locations that are not used/needed, just bloats drop downs and can confuse users



with locations as 
(
    select * from {{ ref('dim_location')}} 
),

locations_with_data as 
(
    select * from {{ ref('int_get_locations_with_fact_data')}} 
),


final as (
    
    select
        
        locations.location_id as location_id,
        locations.location_key,

        rec_type as rec_type,

        company_code as company_code,
        sales_org_id as sales_org_id,
        sales_org as sales_org,
        brand_grp as brand_grp,
        brand_id as brand_id,
        brand as brand,
        brand_upper as brand_upper,

        case when locations.distr_chnl_id like 'I%' then 'Direct'
             when locations.distr_chnl_id like 'M%' then 'Direct'
             when locations.distr_chnl_id like 'W%' then 'Wholesale'
             else 'retail'
        end as channel_flag,

        locations.distr_chnl_id as distr_chnl_id,
        distr_chnl as distr_chnl,

        case when locations.distr_chnl_id != '' 
             then case when locations.distr_chnl != ''
                       then locations.distr_chnl_id || ' - ' || distr_chnl
                       else locations.distr_chnl_id
                  end
            else ''
        end as distr_chnl_id_name,

        region_id as region_id,
        region as region,
        case when region_id != '' 
             then case when region_id != ''
                       then region_id || ' - ' || region
                       else region_id
                 end
             else ''
        end as region_id_name,
        sub_region_id as sub_region_id,
        sub_region as sub_region,
        district_id as district_id,
        district as district,
        case when district_id != '' 
             then case when district_id != ''
                      then district_id || ' - ' || district
                      else district_id
                 end
             else ''
        end as district_id_name,
        store_num as store_num,
        store as store,
        case when store_num != '' 
             then case when store_num != '' and store != ''
                       then store_num || ' - ' || store
                       else store_num
                  end
            else ''
        end as store_num_name,
        customer_store_num as customer_store_num,
        store_cat as store_cat,
        store_country as store_country,
        store_cat_id as store_cat_id,
        purchasing_org as purchasing_org,
        location_type_id as location_type_id,
        store_type_id as store_type_id,
        store_size as store_size,
        merch_type_id as merch_type_id,
        store_opened_date as store_opened_date,
        store_comp_ind as store_comp_ind,
        store_closed_date as store_closed_date,
        store_opened_year as store_opened_year,
        shoes as shoes,
        ind_1 as ind_1,
        store_ship_zone as store_ship_zone,
        lead_time as lead_time,
        store_mon_open_hrs as store_mon_open_hrs,
        store_tue_open_hrs as store_tue_open_hrs,
        store_wed_open_hrs as store_wed_open_hrs,
        store_thu_open_hrs as store_thu_open_hrs,
        store_fri_open_hrs as store_fri_open_hrs,
        store_sat_open_hrs as store_sat_open_hrs,
        store_sun_open_hrs as store_sun_open_hrs,
        store_time_zone as store_time_zone,
        store_pre_open_date as store_pre_open_date,
        supplying_site as supplying_site,
        store_street_name as store_street_name,
        store_address as store_address,
        store_location as store_location,
        store_state as store_state,
        store_postal_code as store_postal_code,
        store_telephone_num as store_telephone_num,
        store_fax_num as store_fax_num,
        store_division_ind as store_division_ind,
        geo_height as geo_height,
        store_latitude as store_latitude,
        store_longitute as store_longitute,
        factory_cal_id as factory_cal_id,
        objvers as objvers,
        mall_rank as mall_rank,
        client_type_id as client_type_id,
        store_size_profile_id as store_size_profile_id,
        store_level as store_level,
        store_concept as store_concept,
        annual_plan as annual_plan,
        currency as currency,
        language_key as language_key,
        local_currency as local_currency,
        location_type as location_type,
        store_type as store_type,
        merch_type as merch_type,
        climate_q1 as climate_q1,
        climate_q1_desc as climate_q1_desc,
        climate_q2_id as climate_q2_id,
        climate_q2 as climate_q2,
        climate_q3 as climate_q3,
        climate_q4 as climate_q4,
        client_type as client_type,
        store_size_profile as store_size_profile,
        store_level_desc as store_level_desc,
        total_sf as total_sf,
        w_sf as w_sf,
        m_sf as m_sf,
        cc_sf as cc_sf,
        slssqft_non_app as slssqft_non_app,
        slssqft_shoes as slssqft_shoes,
        slssqft_girls as slssqft_girls,
        slssqft_open1 as slssqft_open1,
        slssqft_open2 as slssqft_open2,
        slssqft_open3 as slssqft_open3,
        slssqft_open4 as slssqft_open4,
        email_addr as email_addr,
        concession as concession,
        cash_top as cash_top,
        comp_noncomp as comp_noncomp,
        covid_close_date as covid_close_date,
        covid_reopen_date as covid_reopen_date,
        men_suit as men_suit,
        segm_fash as segm_fash,
        segm_traf as segm_traf,
        store_kids_lvl as store_kids_lvl,
        store_mall_type as store_mall_type,
        store_men_lvl as store_men_lvl,
        store_wmn_lvl as store_wmn_lvl,
        wmn_suit as wmn_suit,
        wmn_swim as wmn_swim,
        dnm_mws as dnm_mws,
        gender_type as gender_type,
        m_cash_top as m_cash_top,
        monogram as monogram,
        mw_cashm_relux as mw_cashm_relux,
        mwl_cozy_shop as mwl_cozy_shop,
        mw_snkr_shop as mw_snkr_shop,
        plus as plus,
        resort as resort,
        tot_lvl as tot_lvl,
        cust_type as cust_type,
        store_city as store_city,
        str_w_lvl_chg_date as str_w_lvl_chg_date,
        str_m_lvl_chg_date as str_m_lvl_chg_date,
        str_k_lvl_chg_date as str_k_lvl_chg_date,
        assrt_chg_date as assrt_chg_date,
        concept_chg as concept_chg,
        concept_chg_date as concept_chg_date,
        assrt_chg as assrt_chg,
        cc_uniform as cc_uniform,
        jc_sister_str as jc_sister_str,
        mw_sister_str as mw_sister_str,
        fty_sister_str as fty_sister_str,
        exp_fw_bags as exp_fw_bags,
        wmns_outerwear as wmns_outerwear,
        control as control,

        collab_stores,
        dress_group,
        es_curbside_pick_up_open_date,
        market,
        men_s_level_balance_of_depts,
        men_s_level_denim,
        men_s_level_fw,
        men_s_specialty,
        promo_holdout_group,
        shorts_group,
        temp_closure_date,
        temp_re_open_date,
        test_group,
        total_store_sf, 
        w_cash_top,
        w_denim_level,
        mw_luxe,

        0 as batch_key,
        CAST(null AS TIMESTAMP_NTZ) as create_timestamp,
        current_timestamp as update_timestamp

    from locations


    -- include only locations where fact activity exists
    inner join locations_with_data
    on locations.location_key = locations_with_data.location_key


    -- skip any bad records
    where ((locations.distr_chnl_id is not null and locations.distr_chnl_id != '') or (locations.distr_chnl_id = '' and brand_id != ''))


)


select * from final


