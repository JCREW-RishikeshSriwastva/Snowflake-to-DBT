WITH source AS (
    SELECT
        material,
        zgeneric,
        zpp_art,
        plant,
        distr_chan,
        zmkdnstat,
        rt_season,
        rt_seayr,
        netprice,
        comp_code,
        stor_loc,
        salesorg,
        calday,
        plantcat,
        loc_currcy,
        base_uom,
        zinvcval,
        zinvrval,
        zohcost,
        zohcsta,
        zohcstb,
        zohcstd,
        zohcstq,
        zohretail,
        zohunit,
        zohunta,
        zohuntb,
        zohuntd,
        zohuntq,
        zohrtla,
        zohrtlb,
        zohrtld,
        zohrtlq,
        zorgprc,
        zpdohcst,
        zpdohunt,
        zpdohuntq,
        zpohcsta,
        zpohcstb,
        zpohcstd,
        zpohcstq,
        zpohunit,
        zpohunta,
        zpohuntb,
        zpohuntd,
        zpsnrunts,
        zsnrcost,
        zsnrretl,
        zsnrunits,
        ztagprc,
        ztcostval,
        ztorgval,
        ztotstobu,
        ztrtlval,
        update_ts
    FROM
        {{ source('edw', 't_inventory_daily') }}
),

legacy_inventory_daily AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'material',
            'plant',
            'zpp_art',
            'zmkdnstat',
            'rt_season',
            'rt_seayr',
            'distr_chan',
            'netprice']) }} AS pk,
        material AS material_id,
        plant AS store_number,
        COALESCE(zgeneric, '') AS generic_material_id,
        COALESCE(zpp_art, '') AS prepack_material_id,
        COALESCE(zmkdnstat, '') AS markdown_status,
        COALESCE(rt_season, '') AS season_code,
        TRY_CAST(rt_seayr AS INTEGER) AS season_year,
        comp_code AS company_code,
        COALESCE(stor_loc, '') AS storage_location,
        COALESCE(distr_chan, '') AS distribution_channel,
        COALESCE(salesorg, '') AS sales_organization,
        TO_DATE(TO_CHAR(calday), 'yyyymmdd') AS calendar_date,
        plantcat AS store_category,
        COALESCE(loc_currcy, '') AS currency,
        COALESCE(base_uom, '') AS base_uom,
        ROUND(zorgprc, 2) AS original_retail_price,
        ROUND(ztagprc, 2) AS ticket_price,
        ROUND(netprice, 2) AS net_price,
        ROUND(SUM(zinvcval), 2) AS inventory_cost,
        ROUND(SUM(zinvrval), 2) AS inventory_retail_price,
        ROUND(SUM(zohcost), 2) AS cost_on_hand,
        ROUND(SUM(zohretail), 2) AS retail_on_hand,
        ROUND(SUM(zohunit)) AS units_on_hand,
        ROUND(SUM(ztotstobu)) AS total_physical_inventory,
        ROUND(SUM(ztcostval), 2) AS total_cost_value,
        ROUND(SUM(ztorgval), 2) AS end_of_period_original_amount,
        ROUND(SUM(ztrtlval), 2) AS end_of_period_retail_value,
        ROUND(SUM(zsnrcost), 2) AS shipped_not_received_cost,
        ROUND(SUM(zsnrretl), 2) AS shipped_not_received_retail,
        ROUND(SUM(zsnrunits)) AS shipped_not_received_units,
        ROUND(SUM(zohcsta), 2) AS cost_on_hand_unrestricted,
        ROUND(SUM(zohrtla), 2) AS retail_on_hand_unrestricted,
        ROUND(SUM(zohunta)) AS units_on_hand_unrestricted,
        ROUND(SUM(zohcstb), 2) AS cost_on_hand_pending,
        ROUND(SUM(zohrtlb), 2) AS retail_on_hand_pending,
        ROUND(SUM(zohuntb)) AS units_on_hand_pending,
        ROUND(SUM(zohcstd), 2) AS cost_on_hand_blocked,
        ROUND(SUM(zohrtld), 2) AS retail_on_hand_blocked,
        ROUND(SUM(zohuntd)) AS units_on_hand_blocked,
        ROUND(SUM(zohcstq), 2) AS cost_on_hand_rework,
        ROUND(SUM(zohrtlq), 2) AS retail_on_hand_rework,
        ROUND(SUM(zohuntq)) AS units_on_hand_rework,
        ROUND(SUM(zpdohcst), 2) AS prepack_cost_on_hand,
        ROUND(SUM(zpohunit)) AS prepack_units_on_hand,
        ROUND(SUM(zpsnrunts)) AS prepack_shipped_not_received_units,
        ROUND(SUM(zpohcsta), 2) AS prepack_cost_on_hand_unrestricted,
        ROUND(SUM(zpohcstb), 2) AS prepack_cost_on_hand_pending,
        ROUND(SUM(zpohcstd), 2) AS prepack_cost_on_hand_blocked,
        ROUND(SUM(zpohcstq), 2) AS prepack_cost_on_hand_rework,
        ROUND(SUM(zpohunta)) AS prepack_units_on_hand_unrestricted,
        ROUND(SUM(zpohuntb)) AS prepack_units_on_hand_pending,
        ROUND(SUM(zpohuntd)) AS prepack_units_on_hand_blocked,
        ROUND(SUM(zpdohuntq)) AS prepack_units_on_hand_rework,
        MAX(update_ts) AS updated_at
    FROM source
    GROUP BY ALL
    HAVING
        -- We don't want rows where all metrics sum up to zero
        GREATEST(
            ABS(SUM(zinvcval)),  -- inventory_cost
            ABS(SUM(zinvrval)),  -- inventory_retail_price
            ABS(SUM(ztcostval)),  -- total_cost_value
            ABS(SUM(ztorgval)),  -- end_of_period_original_amount
            ABS(SUM(ztrtlval)),  -- end_of_period_retail_value
            ABS(SUM(zohcost)),  -- cost_on_hand
            ABS(SUM(zohretail)),  -- retail_on_hand
            ABS(SUM(zohunit)),  -- units_on_hand
            ABS(SUM(zsnrcost)),  -- shipped_not_received_cost
            ABS(SUM(zsnrretl)),  -- shipped_not_received_retail
            ABS(SUM(zsnrunits)),  -- shipped_not_received_units
            ABS(SUM(zohcsta)),  -- cost_on_hand_unrestricted 
            ABS(SUM(zohrtla)),  -- retail_on_hand_unrestricted 
            ABS(SUM(zohunta)),  -- units_on_hand_unrestricted
            ABS(SUM(zohcstb)),  -- cost_on_hand_pending
            ABS(SUM(zohrtlb)),  -- retail_on_hand_pending
            ABS(SUM(zohuntb)),  -- units_on_hand_pending
            ABS(SUM(zohcstd)),  -- cost_on_hand_blocked
            ABS(SUM(zohrtld)),  -- retail_on_hand_blocked
            ABS(SUM(zohuntd)),  -- units_on_hand_blocked
            ABS(SUM(zohcstq)),  -- cost_on_hand_rework
            ABS(SUM(zohrtlq)),  -- retail_on_hand_rework
            ABS(SUM(zohuntq)),  -- units_on_hand_rework
            ABS(SUM(zpdohcst)),  -- prepack_cost_on_hand
            ABS(SUM(zpohunit)),  -- prepack_units_on_hand
            ABS(SUM(zpohcsta)),  -- prepack_cost_on_hand_unrestricted
            ABS(SUM(zpohcstb)),  -- prepack_cost_on_hand_pending
            ABS(SUM(zpohcstd)),  -- prepack_cost_on_hand_blocked
            ABS(SUM(zpohcstq)),  -- prepack_cost_on_hand_rework
            ABS(SUM(zpohunta)),  -- prepack_units_on_hand_unrestricted
            ABS(SUM(zpohuntb)),  -- prepack_units_on_hand_pending
            ABS(SUM(zpohuntd)),  -- prepack_units_on_hand_blocked
            ABS(SUM(zpdohuntq))  -- prepack_units_on_hand_rework
        ) != 0
)

SELECT * FROM legacy_inventory_daily
