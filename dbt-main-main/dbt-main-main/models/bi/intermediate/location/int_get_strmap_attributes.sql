{{
  config(
    materialized = "view",
  )
}}

with str_map as 
(
    select * from {{ source('edw', 't_str_map') }} 
),

final as (

    select
        plant as location_id,

        -- get the max value for every needed attribute (as there can be > 1 row per plant in this table)
        -- current handling empty/0/null cases to get all '' for all missing type values
        -- this will need to be changed, based on any upstream name changing in later phases
        -- no renaming here, just a simple max process
        -- when t_strmap is fully engaged in Phase 2, we will

        max(case when z_strcpt like '0000%' or z_strcpt is null or z_strcpt = '#N/A' then '' else z_strcpt end) as store_concept,
        max(case when z_strfoc like '0%' or z_strfoc is null then '' else z_strfoc end) as str_m_lvl_chg_date,
        max(case when z_strklv like '0000%' or z_strklv is null then '' else z_strklv end) as store_kids_lvl,
        max(case when z_strmkt like '0%' or z_strmkt is null then '' else z_strmkt end) as str_w_lvl_chg_date,
        max(case when z_strmlv like '0000%' or z_strmlv is null then '' else z_strmlv end) as store_men_lvl,
        max(case when z_strmr like '0000%' or z_strmr is null then '' else z_strmr end) as mall_rank,
        max(case when z_strmt like '0000%' or z_strmt is null or z_strmt = '#N/A'then '' else z_strmt end) as store_mall_type,
        max(case when z_strst like '0000%' or z_strst is null then '' else z_strst end) as store_state,
        max(case when z_strwlv like '0000%' or z_strwlv is null then '' else z_strwlv end) as store_wmn_lvl,
        max(case when zcashtop like '0000%' or zcashtop is null then '' else zcashtop end) as cash_top,
        max(case when zclimate2 = '0' or zclimate2 is null then '' else zclimate2 end) as climate_q2_id,
        max(case when zclimate3 = '0' or zclimate3 is null then '' else zclimate3 end) as climate_q3,
        max(case when zclimate4 = '0' or zclimate4 is null then '' else zclimate4 end) as climate_q4,
        max(case when zclosedt like '0000%' or zclosedt is null 
                 then NULL
                 else try_to_date(left(cast(zclosedt as varchar(10)),4) || '-' || right(left(cast(zclosedt as varchar(10)),6),2) || '-' || right(cast(zclosedt as varchar(10)),2) ) 
            end) as covid_close_date,
        max(case when zcompncom like '0000%' or zcompncom is null then '' else zcompncom end) as comp_noncomp,
        max(case when zmen_suit like '0000%' or zmen_suit is null then '' else zmen_suit end) as men_suit,
        max(case when zpcomncom like '0000%' or zpcomncom is null then '' else zpcomncom end) as str_k_lvl_chg_date,
        max(case when zreopendt like '0000%' or zreopendt is null 
                 then NULL 
                 else try_to_date(left(cast(zreopendt as varchar(10)),4) || '-' || right(left(cast(zreopendt as varchar(10)),6),2) || '-' || right(cast(zreopendt as varchar(10)),2) ) 
            end) as covid_reopen_date,
        max(case when zscli_typ = '0' or zscli_typ is null then '' else zscli_typ end) as climate_q1,
        max(case when zseg_fasn like '0000%' or zseg_fasn is null then '' else zseg_fasn end) as segm_fash,
        max(case when zseg_trfc like '0000%' or zseg_trfc is null then '' else zseg_trfc end) as segm_traf,
        max(case when zsg_sqft like '0000%' or zsg_sqft is null then '' else zsg_sqft end) as total_sf,
        max(case when zsloc_typ like '0000%' or zsloc_typ is null then '' else zsloc_typ end) as location_type_id,
        max(case when zslssqt1 like '0000%' or zslssqt1 is null then '' else zslssqt1 end) as w_sf,
        max(case when zslssqt2 like '0000%' or zslssqt2 is null then '' else zslssqt2 end) as m_sf,
        max(case when zslssqt5 like '0000%' or zslssqt5 is null then '' else zslssqt5 end) as cc_sf,
        max(case when zstr_map_zdnmmws like '0%' or zstr_map_zdnmmws is null then '' else zstr_map_zdnmmws end) as dnm_mws,
        max(case when zstr_map_zgndrtyp like '0%' or zstr_map_zgndrtyp is null then '' else zstr_map_zgndrtyp end) as gender_type,
        max(case when zstr_map_zmapattr10 like '0%' or zstr_map_zmapattr10 is null then '' else zstr_map_zmapattr10 end) as exp_fw_bags,
        max(case when zstr_map_zmapattr11 like '0%' or zstr_map_zmapattr11 is null then '' else zstr_map_zmapattr11 end) as wmns_outerwear,
        max(case when zstr_map_zmapattr2 like '0%' or zstr_map_zmapattr2 is null then '' else zstr_map_zmapattr2 end) as cust_type,
        max(case when zstr_map_zmapattr3 like '0%' or zstr_map_zmapattr3 is null then '' else zstr_map_zmapattr3 end) as concept_chg,
        max(case when zstr_map_zmapattr4 like '0%' or zstr_map_zmapattr4 is null then '' else zstr_map_zmapattr4 end) as concept_chg_date,
        max(case when zstr_map_zmapattr5 like '0%' or zstr_map_zmapattr5 is null then '' else zstr_map_zmapattr5 end) as assrt_chg,
        max(case when zstr_map_zmapattr6 like '0%' or zstr_map_zmapattr6 is null then '' else zstr_map_zmapattr6 end) as cc_uniform,
        max(case when zstr_map_zmapattr7 like '0%' or zstr_map_zmapattr7 is null then '' else zstr_map_zmapattr7 end) as jc_sister_str,
        max(case when zstr_map_zmapattr8 like '0%' or zstr_map_zmapattr8 is null then '' else zstr_map_zmapattr8 end) as mw_sister_str,
        max(case when zstr_map_zmapattr9 like '0%' or zstr_map_zmapattr9 is null then '' else zstr_map_zmapattr9 end) as fty_sister_str,
        max(case when zstr_map_zmcshtop like '0%' or zstr_map_zmcshtop is null then '' else zstr_map_zmcshtop end) as m_cash_top,
        max(case when zstr_map_zmluxe like '0%' or zstr_map_zmluxe is null then '' else zstr_map_zmluxe end) as control,
        max(case when zstr_map_zmongrm like '0%' or zstr_map_zmongrm is null then '' else zstr_map_zmongrm end) as monogram,
        max(case when zstr_map_zmwcshmrelx like '0%' or zstr_map_zmwcshmrelx is null then '' else zstr_map_zmwcshmrelx end) as mw_cashm_relux,
        max(case when zstr_map_zmwlcshps like '0%' or zstr_map_zmwlcshps is null then '' else zstr_map_zmwlcshps end) as mwl_cozy_shop,
        max(case when zstr_map_zmwsnkrshp like '0%' or zstr_map_zmwsnkrshp is null then '' else zstr_map_zmwsnkrshp end) as mw_snkr_shop,
        max(case when zstr_map_zplus like '0%' or zstr_map_zplus is null then '' else zstr_map_zplus end) as plus,
        max(case when zstr_map_zresort like '0%' or zstr_map_zresort is null then '' else zstr_map_zresort end) as resort,
        max(case when zstr_map_ztotlvl like '0%' or zstr_map_ztotlvl is null then '' else zstr_map_ztotlvl end) as tot_lvl,
        max(case when zstr_map_zwluxe like '0%' or zstr_map_zwluxe is null then '' else zstr_map_zwluxe end) as assrt_chg_date,
        max(case when zwmn_suit like '0000%' or zwmn_suit is null then '' else zwmn_suit end) as wmn_suit,
        max(case when zwmn_swim like '0000%' or zwmn_swim is null then '' else zwmn_swim end) as wmn_swim


    from str_map
    
    group by location_id


)


select * from final