with source as (
    select {{ dbt_utils.star(from=source('edw', 't_product')) }}
    from {{ source('edw', 't_product') }}
),

renamed as (
    select
        -- identifiers
        material as material_id,

        -- Product sizing and fit attributes
        _BIC_ZEXT_SIZE as extended_size,
        ZC_ATTR02 as extended_size_name,
        ZPRPOINT as price_point,
        ZSILHOET as silhouette,
        _BIC_ZSTRETCH as stretch,
        _BIC_ZWAIST as waist_size,
        zsizekey as size_key,
        
        -- Web and occasion attributes
        WEBOCCASION as web_occasion,
        ZOCCSION as occasion,
        
        -- Physical characteristics
        _BIC_ZBODLNTH as body_length,
        _BIC_ZCONSTRC as construction,
        ZHEM as hem,
        _BIC_ZNECKRSE as neckline_rise,
        
        -- Customer and market attributes
        ZCUSTOMR as customer,
        ZDETAIL as detail,
        _BIC_ZDIGNITY as dignity,
        
        -- Boolean flags
        case 
            when _BIC_ZBASIC = 'X' then true 
            else false 
        end as is_basic,
        
        -- Fabric and material attributes
        _BIC_ZFABSPCF as fabric_specific,
        _BIC_ZLONGVTY as longevity,
        ZPATTERN as pattern,
        
        -- Strategic and business attributes
        BIGIDEA as big_idea,
        DIRECTROLLOUTCODE as direct_rollout_code,
        RETAILROLLOUTCODE as retail_rollout_code,
        ZCOMP_PRI as initial_ticket_price,
        ZK_CAITP as initial_ticket_price_canada,
        
        -- Color and style attributes
        ZCLRFMLY as color_family,
        _BIC_ZSLVFTBX as fashion_bucket,
        styledescription as style_id_name,

        --fields for product control report
        ZSILHOUET as silhouette_code,
        ZGENERIC as generic_id,
        ZCOLORCD as color_code,
        ZSIZEKEY as size_code,
        MATL_CAT as material_category,
        MATL_CAT_T as material_category_text,
        EANUPC as eanupc,
        MATERIAL_T as material_id_text,
        ZGENERIC_T as generic_id_text,
        ZCOLORCD_T as color_code_text,
        ZSIZEKEY_T as size_key_text,
        CREATEDON as created_at_date,
        CREATEDBY as created_by,
        BASE_UOM as base_uom,
        GROSS_WT as gross_weight,
        NET_WEIGHT as net_weight,
        RT_SEASON as season_code,
        RT_SEAYR as season_year,
        ZSEASONCD as season_year_code,
        ZSEASONGP as season_group,
        RT_SEASON_ZSEASONGP as fashion_basic_indicator,
        RT_SEASON_ZFSHPYMD as fashion_pyramid,
        RT_SEASON_T as season_code_text,
        MATL_TYPE as material_type,
        DIVISION as billing_division,
        MATL_GROUP as material_group,
        ZDIVSION as division,
        ZLINE as line,
        ZDEPMNT as department,
        ZTOTDEPT as total_department,
        ZNEWCLASS as class,
        ZSUB_CLS as subclass,
        ZDIVGRP as division_group,
        ZLINE_T as line_text,
        ZDEPMNT_T as department_text,
        ZNEWCLASS_T as class_text,
        ZDIVSION_T as division_text,
        ZSUB_CLS_T as subclass_text,
        ZDIVGRP_T as division_group_text,
        ZTOTDEPT_T as total_department_text,
        VENDOR as vendor_id,
        NET_PRICE as net_price,
        DOC_CURRCY as currency,
        ZC_CMPBR as brand_code,
        ZC_CMPBR_T as brand_code_text,
        ZPRDEVNO as product_development_id,
        ZC_WSTAW as hts_code,
        CM_CDT1 as cm_cdt1,
        CM_CDT1_TXTMD as cm_cdt1_txtmd,
        CM_ADT1_TXTLG as cm_adt1_txtlg,
        ZTREAMNT as treatment,
        ZFABRIC as fabric,
        RT_SUPS as source_of_supply,
        _BIC_ZFAC_SSN as factory_season,
        PROD_HIER as product_hierarchy,
        RT_PRBAND as price_band_category,
        RT_PRRULE as procurement_rule,
        ZFABMAIN as fabric_main,
        ZMERCHFT as merchandise_fit,
        ZLABEL as label,
        ZCOLHUE as color_hue,
        ZFRANCHS as franchise,
        _BIC_ZSUTNBLT as sustainability,
        _BIC_ZBOYGIRL as boygirl,
        _BIC_ZPLMPNUM as plm_product_number,
        _BIC_ZPLMCLWN as plm_colorway_number,
        _BIC_ZDMNWHLM as denim_wash_heel_mw,
        _BIC_ZFR_DATE2 as fr_date2,
        _BIC_ZFR_DATEN as fr_daten,
        _BIC_ZFEDITION as first_edition,
        _BIC_ZLEDITION as limited_edition,
        _BIC_ZDEXCL_FL as dexcl_fl,
        _BIC_ZPASTYLE as parent_style,
        PLMPRODUCTDESCRIPTION as plm_product_description,
        BASESTYLEDESC as base_style_description,
        PLMCOLORWAYDESCRIPTION as plm_colorway_description,
        CHARITABLE as charitable,
        SIZESET as size_set,
        GIFTBOXOPTION as gift_box_option,
        HEMOPTION as hem_option,
        KNITWOVENOPTION as knit_woven_option,
        RETAILTICKETTYPE as retail_ticket_type,
        FACTORYTICKETTYPE as factory_ticket_type,
        TECHNICALDESCLINE1 as technical_desc_line_1,
        TECHNICALDESCLINE2 as technical_desc_line_2,
        TECHNICALDESCLINE3 as technical_desc_line_3,
        TECHNICALDESCLINE4 as technical_desc_line_4,
        TECHNICALDESCLINE5 as technical_desc_line_5,
        WEBSILHOUETTE3 as web_silhouette_3_id,
        NEWREPEAT as new_repeat,
        update_ts AS updated_at

    from source
)

select * from renamed

