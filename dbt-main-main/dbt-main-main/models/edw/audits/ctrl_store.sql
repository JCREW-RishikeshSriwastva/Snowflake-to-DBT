/*
    Notes:
    To get the detailed rows that are not aligned, take the snowflake query generated from this model
            and replace: select * from final
                with: select * from all_records where in_a = false or in_b = false order by 1

*/

{% set old_store %}

SELECT 
        plant as store_number,
        country,
        distr_chan as distribution_channel,
        coalesce(factcal_id,'') factcal_id,
        plantcat as store_category,
        coalesce(postal_cd,'') as postal_code,
        purch_org as purchasing_org,
        coalesce(region,'') AS state,
        rt_custpl AS customer_id,
        salesorg AS sales_org,
        coalesce(zregion,'') AS region_code,
        coalesce(zdistrict,'') AS district_code,
        trim(zstot_siz) AS store_total_size,
        (case when zsd_opnd like '0000%' or zsd_opnd is null 
              then NULL
              else 
               try_to_date(left(cast(zsd_opnd as varchar(10)),4) || '-' || 
               right(left(cast(zsd_opnd as varchar(10)),6),2) || '-' || 
               right(cast(zsd_opnd as varchar(10)),2))
             END) AS store_opened_date,
        zcomps_cd AS store_comp_indicator,
        coalesce(city,'') AS city,
        (case when zsd_close like '0000%' or zsd_close is null 
                 then NULL
             else 
             try_to_date(left(cast(zsd_close as varchar(10)),4) || '-' || 
             right(left(cast(zsd_close as varchar(10)),6),2) || '-' || 
             right(cast(zsd_close as varchar(10)),2))
             END) AS store_closed_date,
        case when zindict2 is null then '' else zindict2 end AS telephone_number,
        case when zindict3 is null then '' else zindict3 end AS fax_number,
        coalesce(zindict5,'') AS sub_region_code,
        (case when zship_mon is null then '00:00:00-00:00:00' else zship_mon END) AS store_hours_mon,
        (case when zship_tus is null then '00:00:00-00:00:00' else zship_tus END) AS store_hours_tus,
        (case when zship_wed is null then '00:00:00-00:00:00' else zship_wed END) AS store_hours_wed,
        (case when zship_thu is null then '00:00:00-00:00:00' else zship_thu END) AS store_hours_thu,
        (case when zship_fri is null then '00:00:00-00:00:00' else zship_fri END) AS store_hours_fri,
        (case when zship_sat is null then '00:00:00-00:00:00' else zship_sat END) AS store_hours_sat,
        (case when zship_sun is null then '00:00:00-00:00:00' else zship_sun END) AS store_hours_sun,
        comp_code,
        zsupp_sl AS region_group,
        currency as store_currency,
        langu AS store_language,
        coalesce(zstreet,'') AS store_street_name,
        zcrewind AS layout,
        zstrzone AS time_zone,
        distr_chan_t AS distribution_channel_name,
        coalesce(zregion_t,'') AS region,
        --plant_t AS store_name, --excluding from comparison as lot of legacy values are truncated and inaccurate
        salesorg_t AS sales_org_name,
        coalesce(sub_region,'')  sub_region,
        case when zindict6 is null then '' else ltrim(zindict6,0) end AS store_address_number,
        (case when zpropdt like '0000%' or zpropdt is null 
              then NULL
              else 
               try_to_date(left(cast(zpropdt as varchar(10)),4) || '-' || 
               right(left(cast(zpropdt as varchar(10)),6),2) || '-' || 
               right(cast(zpropdt as varchar(10)),2))
             END) AS store_preopen_date,
        zsemail AS store_email,
        zc_cusgrp AS concession_group,
        coalesce(zdistrict_t,'') AS district

    FROM EDW.ANALYTICS.T_STORE
    WHERE distribution_channel is not null

{% endset %}

{% set new_store %}
    SELECT
        store_number,
        country,
        distribution_channel,
        coalesce(factcal_id,'') factcal_id,
        store_category,
        coalesce(postal_code,'') postal_code,
        purchasing_org,
        coalesce(state,'') state,
        customer_id,
        sales_org,
        coalesce(region_code,'') region_code,
        coalesce(district_code,'') district_code,
        trim(store_total_size) store_total_size,
        store_opened_date,
        store_comp_indicator,
        coalesce(city,'') AS city,
        store_closed_date,
        telephone_number,
        fax_number,
        coalesce(sub_region_code,'') sub_region_code,
        store_hours_mon,
        store_hours_tus,
        store_hours_wed,
        store_hours_thu,
        store_hours_fri,
        store_hours_sat,
        store_hours_sun,
        comp_code,
        (case when region_group = '' then null else region_group end) AS region_group,
        store_currency,
        store_language,
        coalesce(store_street_name,'') store_street_name,
        (case when layout = '' then null else layout end) AS layout,
        time_zone,
        distribution_channel_name,
        coalesce(region,'') region,
        -- store_name, --excluding as lot of legacy values are truncated and inaccurate
        sales_org_name,
        coalesce(sub_region,'') sub_region,
        store_address_number,
        store_preopen_date,
        store_email,
        concession_group,
        coalesce(district,'') district,
    FROM {{ ref('store')}}
    LEFT JOIN {{ref('test_plants')}}
    ON store_number = test_plant_id
    WHERE test_plant_id is NULL
{% endset %}


{{ 
    audit_helper.compare_queries(
        a_query=old_store,
        b_query=new_store,
        primary_key = "store_number",
        summarize = true
    )
}}
