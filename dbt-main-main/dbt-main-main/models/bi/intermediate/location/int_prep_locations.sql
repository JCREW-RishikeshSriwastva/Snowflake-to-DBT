{{
  config(
    materialized = "view"
  )
}}


-- this model has been updated to use the new "store" model


    select
        
        -- use the plant as the basic location code
        coalesce(store_number,'') as location_id,


        -- keep the natural key, as reference
        case when distribution_channel in ('R3','F4','R6')
             then store_number
             else store_number || '|' || distribution_channel
        end as location_key,

        -- this table has different types of records (STR, CHL, BRD)
        'STR' as rec_type,

        case when distribution_channel in ('I6','R6','W6','F6') then 'Madewell'
             else 'J.Crew' 
        end as brand_grp,
        case when distribution_channel in ('I6','R6','W6','F6') then 'M'
             when distribution_channel in ('I4','F4') then 'F'
             else 'J' 
        end as brand_id,
        case when distribution_channel in ('I6','R6','W6','F6') then 'Madewell'
             when distribution_channel in ('I4','F4') then 'Factory'
             else 'J.Crew' 
        end as brand,
        case when distribution_channel in ('I6','R6','W6','F6') then 'MADEWELL'
             when distribution_channel in ('I4','F4') then 'FACTORY'
             else 'JCREW' 
        end as brand_upper,

        coalesce(distribution_channel,'') as distr_chnl_id,
        coalesce(country,'') as store_country,
        coalesce(store_category,'') as store_cat_id,
        coalesce(postal_code,'') as store_postal_code,
        coalesce(purchasing_org,'') as purchasing_org,
        coalesce(state,'') as store_state,
        coalesce(customer_id,'') as customer_store_num,
        coalesce(sales_org,'') as sales_org_id,
        coalesce(region_code,'') as region_id,
        coalesce(district_code,'') as district_id,
        coalesce(climate_q1,'') as climate_q1,

        '' as location_type_id,
        '' as store_type_id,
        coalesce(store_total_size,0) as store_size,

        '' as merch_type_id,
        store_opened_date as store_opened_date,
        coalesce(store_comp_indicator,'') as store_comp_ind,
        coalesce(store_address,'') as store_address,
        coalesce(city,'') as store_location,

        store_closed_date as store_closed_date,
        coalesce(store_opened_year,0) as store_opened_year,
        '' as shoes,
        '' as ind_1,
        '' as store_ship_zone,
        '' as lead_time,
        coalesce(store_hours_mon,'') as store_mon_open_hrs,
        coalesce(store_hours_tus,'') as store_tue_open_hrs,
        coalesce(store_hours_wed,'') as store_wed_open_hrs,
        coalesce(store_hours_thu,'') as store_thu_open_hrs,
        coalesce(store_hours_fri,'') as store_fri_open_hrs,
        coalesce(store_hours_sat,'') as store_sat_open_hrs,
        coalesce(store_hours_sun,'') as store_sun_open_hrs,
        coalesce(comp_code,'') as company_code,

        store_preopen_date as store_pre_open_date,
        coalesce(region_group,'') as supplying_site,
        coalesce(store_street_name,'') as store_street_name,
        coalesce(layout,'') as store_division_ind,
        coalesce(store_number,'') as store_num,

        case when store_category = 'A' then 'Store' when store_category = 'B' then 'Warehouse' else '' end as store_cat,

        case when coalesce(distribution_channel_name,'') = ''
            then case distribution_channel
                    when 'W3' then 'Wholesale JCrew'
                    when 'W4' then 'Wholesale Factory'
                    else 'Wholesale Madewell'
                end
            else coalesce(distribution_channel_name,'')
        end as distr_chnl,

        coalesce(region,'') as region,
        '' as geo_height,
        coalesce(factcal_id,'') as factory_cal_id,
        coalesce(latitude,0) as store_latitude,
        coalesce(longitude,0) as store_longitute,
        '' as objvers,
        coalesce(women_store_size,0) as w_sf,
        coalesce(men_store_size,0) as m_sf,
        coalesce(climate_q2,'') as climate_q2_id,   -- this should be eliminated
        coalesce(climate_q3,'') as climate_q3,
        coalesce(climate_q4,'') as climate_q4,
        coalesce(mall_rank,'') as mall_rank,
        '' as client_type_id,
        '' as store_size_profile_id,
        coalesce(telephone_number,'') as store_telephone_num,
        coalesce(fax_number,'') as store_fax_num,
        '' as store_level,
        coalesce(store_concept,'') as store_concept,
        '' as annual_plan,
        '' as currency,
        '' as language_key,
        '' as local_currency,
        coalesce(sales_org_name,'') as sales_org,
        coalesce(district,'') as district,
        coalesce(climate_q1,'') as climate_q1_desc,  -- this should be eliminated
        '' as location_type,
        '' as store_type,
        '' as merch_type,
        coalesce(climate_q2,'') as climate_q2,
        '' as client_type,
        '' as store_size_profile,
        '' as store_level_desc,
        coalesce(store_name,'') as store,
        '' as store_time_zone,
        '' as slssqft_non_app,
        '' as slssqft_shoes,
        children_store_size as cc_sf,
        '' as slssqft_girls,
        '' as slssqft_open1,
        '' as slssqft_open2,
        '' as slssqft_open3,
        '' as slssqft_open4,
        coalesce(store_selling_size,0) as total_sf, -- selling sf?
        coalesce(store_email,'') as email_addr,
        coalesce(concession_group,'') as concession,
        '' as cash_top,
        coalesce(comp_noncomp,'') as comp_noncomp,
        to_date(covid_close_date) as covid_close_date,
        to_date(covid_reopen_date) as covid_reopen_date,
        coalesce(mens_suiting,'') as men_suit,
        coalesce(segment_fashion,'') as segm_fash,
        coalesce(segment_traffic,'') as segm_traf,
        coalesce(store_level_kids,'') as store_kids_lvl,
        coalesce(store_mall_type,'') as store_mall_type,
        coalesce(store_level_men,'') as store_men_lvl,
        coalesce(store_level_women,'') as store_wmn_lvl,
        coalesce(womens_suiting,'') as wmn_suit,
        coalesce(womens_swim,'') as wmn_swim,
        '' as dnm_mws,
        '' as gender_type,
        coalesce(m_cash_top,'') as m_cash_top,
        coalesce(monogram,'') as monogram,
        '' as mw_cashm_relux,
        '' as mwl_cozy_shop,
        coalesce(mw_sneaker_shop,'') as mw_snkr_shop,
        coalesce(plus,'') as plus,
        coalesce(resort,'') as resort,
        coalesce(total_level,'') as tot_lvl,
        '' as cust_type,
        coalesce(city,'') as store_city,
        '' as str_w_lvl_chg_date,
        '' as str_m_lvl_chg_date,
        '' as str_k_lvl_chg_date,
        '' as assrt_chg_date,
        '' as concept_chg,
        '' as concept_chg_date,
        coalesce(assortment_change,'') as assrt_chg,
        coalesce(cc_uniform,'') as cc_uniform,
        coalesce(jc_sister_store,'') as jc_sister_str,
        coalesce(mw_sister_store,'') as mw_sister_str,
        coalesce(fa_sister_store,'') as fty_sister_str,
        coalesce(exp_fw_bags,'') as exp_fw_bags,
        coalesce(womens_outerwear,'') as wmns_outerwear,
        '' as control,
        coalesce(sub_region_code,'') as sub_region_id,
        coalesce(sub_region,'') as sub_region,

        -- new items
        coalesce(collab_stores,'') as collab_stores,
        coalesce(dress_group,'') as dress_group,
        to_date(es_curbside_pick_up_open_date) as es_curbside_pick_up_open_date,
        coalesce(market,'') as market,
        coalesce(mens_level_balance_of_depts,'') as men_s_level_balance_of_depts,
        coalesce(mens_denim_level,'') as men_s_level_denim,
        coalesce(mens_level_fw,'') as men_s_level_fw,
        coalesce(mens_specialty,'') as men_s_specialty,
        coalesce(promo_holdout_group,'') as promo_holdout_group,
        coalesce(shorts_group,'') as shorts_group,
        to_date(temp_closure_date) as temp_closure_date,
        to_date(temp_reopen_date) as temp_re_open_date,
        coalesce(test_group,'') as test_group,
        0 as total_store_sf, -- missing?
        --coalesce(total_store_sf,'') as total_store_sf, 
        coalesce(w_cash_top,'') as w_cash_top,
        coalesce(womens_denim_level,'') as w_denim_level,
        coalesce(mw_luxe,'') as mw_luxe



     -- base store table
    from {{ ref('store') }}


