/* store_street_name from sal and adrc.street are not always matching. Most are just partial mismatches but some are complete mismatch
like an address got updated - 1234;
-- select ts.store_number,store_street_name,store_street_name_  from prod_datastore.marts.t_store ts join inbound.mpa.store_attribute_list sal
on to_varchar(ts.store_number) = to_varchar(sal.store_number)
where to_varchar(ts.store_street_name) <> to_varchar(sal.store_street_name_);

*/
WITH t001w AS (
    SELECT
        address_number,
        store_number,
        country,
        distribution_channel,
        factcal_id,
        store_category,
        postal_code,
        purchasing_org,
        customer_id,
        sales_org,
        comp_code,
        distribution_channel_name,
        sales_org_name,
        house_number_street
    FROM {{ ref('stg_sap__t001w') }}
),

adrc AS (
    SELECT
        address_number,
        state,
        city,
        home_city,
        city2,
        house_num1,
        telephone_number,
        fax_number,
        region_group,
        store_language,
        store_address,
        street as store_street_name,
        time_zone,
        store_name,
        region_code,
        region,
        district_code,
        sub_region_code,
        sub_region
    FROM {{ ref('stg_sap__adrc') }}
),

adr6 AS (
    SELECT 
        address_number,
        email_address
    FROM {{ ref('stg_sap__adr6') }}
),

wrf1 AS (
    SELECT
        customer_id,
        store_total_size,
        store_currency,
        layout,
        store_closed_date,
        store_opened_date,
        store_comp_indicator,
        store_opened_year,
        store_hours_mon,
        store_hours_tus,
        store_hours_wed,
        store_hours_thu,
        store_hours_fri,
        store_hours_sat,
        store_hours_sun
    FROM {{ ref('stg_sap__wrf1') }}
),

sal AS (
    SELECT
        store_number,   
        exp_fw_bags,
        womens_suiting,
        es_curbside_pick_up_open_date,
        temp_closure_date,
        store_level_kids,
        womens_outerwear,
        womens_swim,
        store_concept,
        w_cash_top,
        mw_luxe,
        fa_sister_store,
        jc_sister_store,
        market,
        mw_sister_store,
        mw_sneaker_shop,
        plus,
        store_mall_type,
        women_store_size,
        mens_specialty,
        shorts_group,
        mens_suiting,
        mall_rank,
        promo_holdout_group,
        covid_reopen_date,
        men_store_size,
        m_cash_top,
        cc_uniform,
        womens_denim_level,
        covid_close_date,
        total_level,
        latitude,
        longitude,
        test_group,
        mens_level_balance_of_depts,
        resort,
        store_name,
        store_level_men,
        temp_reopen_date,
        collab_stores,
        --store_street_name, see comment above
        store_level_women,
        monogram,
        dress_group,
        segment_traffic,
        children_store_size,
        comp_noncomp,
        mens_level_fw,
        segment_fashion,
        mens_denim_level,
        assortment_change,
        markdown_transfer_store,
        climate_q1,
        climate_q1_code,
        climate_q2,
        climate_q2_code,
        climate_q3,
        climate_q3_code,
        climate_q4,
        climate_q4_code,
        store_selling_size
FROM {{ ref('stg_sharepoint__store_attribute_list') }}
),

knb1 AS (
    SELECT 
        customer_id,
        last_interest_calc_date
    FROM {{ ref('stg_sap__knb1') }}
),

timezone AS (
    SELECT
        time_zone,
        snowflake_timezone
    FROM {{ ref("timezone_abbreviations") }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['t001w.store_number']) }} AS location_key,
    t001w.store_number,
    t001w.country,
    t001w.distribution_channel,
    t001w.factcal_id,
    sal.latitude,
    sal.longitude,
    t001w.store_category,
    t001w.postal_code,
    t001w.purchasing_org,
    adrc.state,
    t001w.customer_id,
    t001w.sales_org,
    adrc.region_code,
    adrc.district_code,
    sal.climate_q1_code,
    wrf1.store_total_size,
    wrf1.store_opened_date,
    wrf1.store_comp_indicator,
    adrc.store_address,
    adrc.city,
    wrf1.store_closed_date,
    wrf1.store_opened_year,
    sal.climate_q2_code,
    sal.climate_q3_code,
    sal.climate_q4_code,
    adrc.telephone_number,
    adrc.fax_number,
    adrc.sub_region_code,
    wrf1.store_hours_mon,
    wrf1.store_hours_tus,
    wrf1.store_hours_wed,
    wrf1.store_hours_thu,
    wrf1.store_hours_fri,
    wrf1.store_hours_sat,
    wrf1.store_hours_sun,
    t001w.comp_code,
    adrc.region_group,
    wrf1.store_currency,
    adrc.store_language,
    adrc.store_street_name,
    wrf1.layout,
    adrc.time_zone,
    timezone.snowflake_timezone,
    t001w.distribution_channel_name,
    adrc.region,
    adrc.store_name,
    t001w.sales_org_name,
    sal.climate_q1,
    sal.climate_q2,
    sal.climate_q3,
    sal.climate_q4,
    adrc.sub_region,
    CASE WHEN t001w.store_number IN ('4053', '4066')
            THEN TRIM(UPPER(SUBSTR(t001w.house_number_street, 1, 9)))
        ELSE UPPER(adrc.house_num1)
    END AS store_address_number, --zindict6 in old
    COALESCE(knb1.last_interest_calc_date, store_opened_date - 90) AS store_preopen_date,
    CASE WHEN adr6.email_address IS NOT null
            THEN UPPER(adr6.email_address)
        WHEN (
            adr6.email_address IS null AND distribution_channel_name IN ('JCREW', 'MADEWELL', 'FACTORY')
            AND REGEXP_LIKE(t001w.store_number, '%[a-zA-Z]%')
            AND t001w.store_number NOT IN ('4022', '4037', '4048', '4051', '4054', '4059', '4062', '4063', '4065', '4066', '4070', '4071', '4073', '4076')
        )
            THEN UPPER(CONCAT('STORE.', t001w.store_number, '@', distribution_channel_name, '.COM'))
        WHEN t001w.store_number IN ('4022', '4037', '4048', '4051', '4054', '4059', '4062', '4063', '4065', '4066', '4070', '4071', '4073', '4076')
            THEN UPPER(CONCAT('STORE.', t001w.store_number, '@JCREW.COM'))
    END AS store_email,
    CASE WHEN (UPPER(adrc.home_city) LIKE '%CLOSE%')
            AND (
                UPPER(adrc.home_city)
                NOT IN (
                        'DR - R3 WAREHOUSE',
                        'J1 - EAST - FACTORY',
                        'X1 - CLOSED REGION JC02',
                        'X2 - CLOSED REGION CA01',
                        'X5 - CLOSED REGION HK01',
                        'X1 - CLOSED REGIONS JC02'
                        )
            ) AND (t001w.store_number NOT IN ('411', '416', '417', '420', '422', '423', '425', '427')) THEN 'CON'
    END AS concession_group,
    CASE WHEN t001w.store_number = '1164' THEN 'NASHVILLE - FACTORY'
    ELSE UPPER(SUBSTR(adrc.city2, 7))
    END AS district,

    --store_attribute_map begins
        exp_fw_bags,
        womens_suiting,
        es_curbside_pick_up_open_date,
        temp_closure_date,
        store_level_kids,
        womens_outerwear,
        womens_swim,
        store_concept,
        w_cash_top,
        mw_luxe,
        fa_sister_store,
        jc_sister_store,
        market,
        mw_sister_store,
        mw_sneaker_shop,
        plus,
        store_mall_type,
        women_store_size,
        men_store_size,
        children_store_size,
        store_selling_size,
        mens_specialty,
        shorts_group,
        mens_suiting,
        mall_rank,
        promo_holdout_group,
        covid_reopen_date,
        m_cash_top,
        cc_uniform,
        womens_denim_level,
        covid_close_date,
        total_level,
        test_group,
        mens_level_balance_of_depts,
        resort,
        store_level_men,
        temp_reopen_date,
        collab_stores,
        -- store_street_name see comment above
        store_level_women,
        monogram,
        dress_group,
        segment_traffic,
        comp_noncomp,
        mens_level_fw,
        segment_fashion,
        mens_denim_level,
        assortment_change,
        markdown_transfer_store,
        CURRENT_TIMESTAMP() as updated_at
FROM t001w
LEFT JOIN adrc
    ON t001w.address_number = adrc.address_number
LEFT JOIN adr6
    ON t001w.address_number = adr6.address_number
LEFT JOIN wrf1
    ON t001w.customer_id = wrf1.customer_id
LEFT JOIN sal
    ON to_varchar(t001w.store_number) = to_varchar(sal.store_number)
LEFT JOIN knb1
    ON t001w.customer_id = knb1.customer_id
LEFT JOIN timezone
    ON adrc.time_zone = timezone.time_zone
