{{
    config(
        materialized="incremental",
        unique_key="pk",
        incremental_strategy="merge",
        on_schema_change="sync_all_columns",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH int_inventory__get_weekly_pricing_attributes AS (
    SELECT
        material_id,
        store_number,
        unit_cost
    FROM
        {{ ref('int_inventory__get_weekly_pricing_attributes') }}
),

mara AS (
    SELECT
        client_id,
        material_id,
        season_code,
        season_year
    FROM
        {{ ref('stg_sap__mara') }}
    WHERE
        NOT is_deleted
),

pricing_channel AS (
    SELECT
        sales_organization,
        distribution_channel,
        material_id,
        valid_from,
        valid_to,
        markdown_status,
        rate
    FROM
        {{ ref('stg_edwprd__fct_prc_chl') }}
    WHERE
        condition_type = 'VKP0'
),

pricing_store AS (
    SELECT
        sales_organization,
        distribution_channel,
        store_number,
        material_id,
        valid_from,
        valid_to,
        markdown_status,
        rate
    FROM
        {{ ref('stg_edwprd__fct_prc_str') }}
    WHERE
        condition_type = 'VKP0'
),

inventory_movements_for_past_month AS (
    SELECT
        NEXT_DAY(DATEADD(DAY, -1, document_posting_date), 'sa') as week_ending_date,
        {{ dbt_utils.star(from=ref('int_inventory__add_latest_prices')) }}
    FROM
        {{ ref('int_inventory__add_latest_prices') }}
    WHERE  -- no last_synced_at filter because we need to calculate latest ticket price for all rows
        document_posting_date >= NEXT_DAY(DATEADD(DAY, -34, CURRENT_DATE), 'sa')
        AND document_posting_date <= PREVIOUS_DAY(CURRENT_DATE, 'sa')
),

inventory_movements_for_past_month_needing_update AS (
    SELECT
        c.week_ending_date,
        {{ dbt_utils.star(from=ref('int_inventory__add_latest_prices'), except=['pk'], relation_alias='a') }}
    FROM
        inventory_movements_for_past_month AS a
    -- Only include rows where the last_synced_at timestamp is after most recent run
    INNER JOIN (
        SELECT
            week_ending_date,
            MAX(last_synced_at) AS last_synced_at
        FROM (
{% if is_incremental() %}
            SELECT
                week_ending_date,
                MAX(last_synced_at) AS last_synced_at
            FROM
                {{ this }}
            GROUP BY 
                week_ending_date
            UNION ALL
{% endif %}
            SELECT
                PREVIOUS_DAY(CURRENT_DATE, 'sa') AS week_ending_date,
                '2000-01-01 00:00:00.000' AS last_synced_at
        )
        GROUP BY
            week_ending_date
    ) AS b
        ON a.week_ending_date = b.week_ending_date
            AND a.last_synced_at >= b.last_synced_at
    -- Get all distinct week-ending dates to apply to each updated material / store since update
    INNER JOIN (
        SELECT NEXT_DAY(DATEADD(DAY, -1, document_posting_date), 'sa') AS week_ending_date
        FROM
            {{ ref('int_inventory__add_latest_prices') }}
        GROUP BY
            NEXT_DAY(DATEADD(DAY, -1, document_posting_date), 'sa')
    ) AS c
        ON c.week_ending_date >= a.week_ending_date
            AND c.week_ending_date <= PREVIOUS_DAY(CURRENT_DATE, 'sa')
    ORDER BY
        c.week_ending_date,
        a.material_id,
        a.store_number
),

calculated_inventory_unit_metrics_for_past_month AS (
    SELECT
        inv.week_ending_date,
        inv.material_id,
        inv.store_number,
        inv.generic_material_id,
        inv.prepack_material_id,
        {{ get_markdown_status('inv.markdown_status', 'pricing_store.markdown_status', 'pricing_channel.markdown_status') }} AS markdown_status,
        COALESCE(mara.season_code, inv.season_code) AS season_code,
        COALESCE(mara.season_year, inv.season_year) AS season_year,
        inv.store_category,
        inv.company_code,
        CASE 
            WHEN inv.storage_location = ''
                THEN 'MAIN'
            ELSE inv.storage_location 
        END AS storage_location,
        inv.distribution_channel,
        inv.sales_organization,
        inv.currency,
        inv.base_uom,
        inv.latest_original_retail_price AS original_retail_price,
        CAST(COALESCE(pricing_store.rate, pricing_channel.rate, inv.latest_ticket_price) AS NUMBER(38,2)) AS ticket_price,
        wpa.unit_cost AS net_price,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '02'
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS units_on_hand,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '02'
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS total_physical_inventory,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '02' AND inv.stock_type = 'H' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS shipped_not_received_units,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '02' AND inv.stock_type = 'A' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS units_on_hand_unrestricted,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '02' AND inv.stock_type = 'B' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS units_on_hand_pending,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '02' AND inv.stock_type = 'D' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS units_on_hand_blocked,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '02' AND inv.stock_type = 'T' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS units_on_hand_rework,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '11'
                    THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS prepack_units_on_hand,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '11' AND inv.stock_type = 'A' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS prepack_units_on_hand_unrestricted,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '11' AND inv.stock_type = 'B' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS prepack_units_on_hand_pending,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '11' AND inv.stock_type = 'D' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS prepack_units_on_hand_blocked,
        ROUND(
            SUM(
                CASE
                    WHEN inv.material_category = '11' AND inv.stock_type = 'T' 
                        THEN inv.stock_quantity
                    ELSE 0
                END
            )
        ) AS prepack_units_on_hand_rework,
        MAX(inv.last_synced_at) AS last_synced_at
    FROM
        inventory_movements_for_past_month_needing_update AS inv
    INNER JOIN 
        int_inventory__get_weekly_pricing_attributes AS wpa
        ON inv.material_id = wpa.material_id
            AND inv.store_number = wpa.store_number
    LEFT JOIN mara
        ON inv.material_id = mara.material_id
    LEFT JOIN pricing_channel
        ON inv.sales_organization = pricing_channel.sales_organization
            AND inv.distribution_channel = pricing_channel.distribution_channel
            AND inv.material_id = pricing_channel.material_id
            AND PREVIOUS_DAY(CURRENT_DATE, 'sa') BETWEEN pricing_channel.valid_from AND pricing_channel.valid_to
    LEFT JOIN pricing_store
        ON inv.sales_organization = pricing_store.sales_organization
            AND inv.distribution_channel = pricing_store.distribution_channel
            AND inv.store_number = pricing_store.store_number
            AND inv.material_id = pricing_store.material_id
            AND PREVIOUS_DAY(CURRENT_DATE, 'sa') BETWEEN pricing_store.valid_from AND pricing_store.valid_to
    GROUP BY ALL
),

filtered_inventory_unit_metrics_for_past_month AS (
    SELECT
        inv.week_ending_date,
        inv.material_id,
        inv.store_number,
        inv.generic_material_id,
        inv.prepack_material_id,
        inv.markdown_status,
        inv.season_code,
        inv.season_year,
        inv.store_category,
        inv.company_code,
        inv.storage_location,
        inv.distribution_channel,
        inv.sales_organization,
        inv.currency,
        inv.base_uom,
        inv.original_retail_price,
        inv.ticket_price,
        inv.net_price,
        inv.units_on_hand,
        inv.total_physical_inventory,
        inv.shipped_not_received_units,
        inv.units_on_hand_unrestricted,
        inv.units_on_hand_pending,
        inv.units_on_hand_blocked,
        inv.units_on_hand_rework,
        inv.prepack_units_on_hand,
        inv.prepack_units_on_hand_unrestricted,
        inv.prepack_units_on_hand_pending,
        inv.prepack_units_on_hand_blocked,
        inv.prepack_units_on_hand_rework,
        inv.last_synced_at
    FROM
        calculated_inventory_unit_metrics_for_past_month AS inv
    WHERE
        inv.last_synced_at < PREVIOUS_DAY(DATEADD(DAY, 1, CURRENT_DATE), 'su')
        -- only include rows with all zeroes on the first day of each week - not for back-postings
        OR GREATEST(
            ABS(COALESCE(inv.units_on_hand, 0)),
            ABS(COALESCE(inv.total_physical_inventory, 0)),
            ABS(COALESCE(inv.shipped_not_received_units, 0)),
            ABS(COALESCE(inv.units_on_hand_unrestricted, 0)),
            ABS(COALESCE(inv.units_on_hand_pending, 0)),
            ABS(COALESCE(inv.units_on_hand_blocked, 0)),
            ABS(COALESCE(inv.units_on_hand_rework, 0)),
            ABS(COALESCE(inv.prepack_units_on_hand, 0)),
            ABS(COALESCE(inv.prepack_units_on_hand_unrestricted, 0)),
            ABS(COALESCE(inv.prepack_units_on_hand_pending, 0)),
            ABS(COALESCE(inv.prepack_units_on_hand_blocked, 0)),
            ABS(COALESCE(inv.prepack_units_on_hand_rework, 0))
        ) != 0
),

inventory_weekly_past_data_full_backfill AS (
    SELECT
        {{ dbt_utils.star(from=ref('stg_edw__t_inventory_weekly'), except=['pk', 'updated_at']) }},
        updated_at AS last_synced_at
    FROM
        {{ ref('stg_edw__t_inventory_weekly') }}
    WHERE
        week_ending_date >= '{{ var('inventory_start_year') }}-01-01'        
)

{% if is_incremental() %}
,
inventory_weekly_current_week AS (
    SELECT
        inv.week_ending_date,
        inv.material_id,
        inv.store_number,
        inv.generic_material_id,
        inv.prepack_material_id,
        inv.markdown_status,
        inv.season_code,
        inv.season_year,
        inv.store_category,
        inv.company_code,
        inv.storage_location,
        inv.distribution_channel,
        inv.sales_organization,
        inv.currency,
        inv.base_uom,
        inv.original_retail_price,
        inv.ticket_price,
        inv.net_price,
        inv.units_on_hand,
        inv.total_physical_inventory,
        inv.shipped_not_received_units,
        inv.units_on_hand_unrestricted,
        inv.units_on_hand_pending,
        inv.units_on_hand_blocked,
        inv.units_on_hand_rework,
        inv.prepack_units_on_hand,
        inv.prepack_units_on_hand_unrestricted,
        inv.prepack_units_on_hand_pending,
        inv.prepack_units_on_hand_blocked,
        inv.prepack_units_on_hand_rework,
        inv.last_synced_at
    FROM
        {{ this }} AS inv
    WHERE
        -- only get current week if initial load for this week has already run
        (
            SELECT 
                COUNT(1)
            FROM
                {{ this }}
            WHERE
                week_ending_date = PREVIOUS_DAY(CURRENT_DATE, 'sa')
        ) > 0
        AND week_ending_date = PREVIOUS_DAY(CURRENT_DATE, 'sa')
        -- for back-postings, we only need the current-week rows that require an update
        AND EXISTS (
            SELECT
                1
            FROM
                inventory_movements_for_past_month_needing_update
            WHERE
                week_ending_date = PREVIOUS_DAY(CURRENT_DATE, 'sa')
                AND material_id = inv.material_id
                AND store_number = inv.store_number
                AND prepack_material_id = inv.prepack_material_id
                AND distribution_channel = inv.distribution_channel
        )
),

inventory_weekly_prior_week AS (
    SELECT
        PREVIOUS_DAY(CURRENT_DATE, 'sa') AS week_ending_date,
        inv.material_id,
        inv.store_number,
        inv.generic_material_id,
        inv.prepack_material_id,
        {{ get_markdown_status('inv.markdown_status', 'pricing_store.markdown_status', 'pricing_channel.markdown_status') }} AS markdown_status,
        COALESCE(mara.season_code, inv.season_code) AS season_code,
        COALESCE(mara.season_year, inv.season_year) AS season_year,
        inv.store_category,
        inv.company_code,
        inv.storage_location,
        inv.distribution_channel,
        inv.sales_organization,
        inv.currency,
        inv.base_uom,
        inv.original_retail_price,
        CASE
            WHEN inv.units_on_hand = 0
                THEN inv.ticket_price
            ELSE COALESCE(pricing_store.rate, pricing_channel.rate, inv.ticket_price) 
        END AS ticket_price,
        wpa.unit_cost AS net_price,
        inv.units_on_hand,
        inv.total_physical_inventory,
        inv.shipped_not_received_units,
        inv.units_on_hand_unrestricted,
        inv.units_on_hand_pending,
        inv.units_on_hand_blocked,
        inv.units_on_hand_rework,
        inv.prepack_units_on_hand,
        inv.prepack_units_on_hand_unrestricted,
        inv.prepack_units_on_hand_pending,
        inv.prepack_units_on_hand_blocked,
        inv.prepack_units_on_hand_rework,
        inv.last_synced_at
    FROM
        {{ this }} AS inv
    INNER JOIN 
        int_inventory__get_weekly_pricing_attributes AS wpa
        ON inv.material_id = wpa.material_id
            AND inv.store_number = wpa.store_number
    LEFT JOIN mara
        ON inv.material_id = mara.material_id
    LEFT JOIN pricing_channel
        ON inv.sales_organization = pricing_channel.sales_organization
            AND inv.distribution_channel = pricing_channel.distribution_channel
            AND inv.material_id = pricing_channel.material_id
            AND PREVIOUS_DAY(CURRENT_DATE, 'sa') BETWEEN pricing_channel.valid_from AND pricing_channel.valid_to
    LEFT JOIN pricing_store
        ON inv.sales_organization = pricing_store.sales_organization
            AND inv.distribution_channel = pricing_store.distribution_channel
            AND inv.store_number = pricing_store.store_number
            AND inv.material_id = pricing_store.material_id
            AND PREVIOUS_DAY(CURRENT_DATE, 'sa') BETWEEN pricing_store.valid_from AND pricing_store.valid_to
    WHERE
        inv.week_ending_date = PREVIOUS_DAY(DATEADD(DAY, -7, CURRENT_DATE), 'sa')
        -- only get prior week if initial load for this week has not already run
        AND (
            SELECT 
                COUNT(1)
            FROM
                {{ this }}
            WHERE
                week_ending_date = PREVIOUS_DAY(CURRENT_DATE, 'sa')
        ) = 0
        -- check that the rows being copied across are not full of zeros
        AND EXISTS (
            SELECT
                material_id,
                store_number,
                prepack_material_id,
                distribution_channel
            FROM
                {{ this }}
            WHERE
                week_ending_date = PREVIOUS_DAY(DATEADD(DAY, -7, CURRENT_DATE), 'sa')
                AND material_id = inv.material_id
                AND store_number = inv.store_number
                AND prepack_material_id = inv.prepack_material_id
                AND distribution_channel = inv.distribution_channel
            GROUP BY
                material_id,
                store_number,
                prepack_material_id,
                distribution_channel
            HAVING
                GREATEST(
                    ABS(SUM(end_of_period_original_amount)),
                    ABS(SUM(units_on_hand)),
                    ABS(SUM(shipped_not_received_retail)),
                    ABS(SUM(shipped_not_received_units)),
                    ABS(SUM(units_on_hand_unrestricted)),
                    ABS(SUM(cost_on_hand_pending)),
                    ABS(SUM(retail_on_hand_pending)),
                    ABS(SUM(units_on_hand_pending)),
                    ABS(SUM(cost_on_hand_blocked)),
                    ABS(SUM(retail_on_hand_blocked)),
                    ABS(SUM(units_on_hand_blocked)),
                    ABS(SUM(prepack_cost_on_hand_unrestricted)),
                    ABS(SUM(prepack_cost_on_hand_pending)),
                    ABS(SUM(prepack_cost_on_hand_blocked)),
                    ABS(SUM(prepack_units_on_hand_unrestricted)),
                    ABS(SUM(prepack_units_on_hand_pending)),
                    ABS(SUM(prepack_units_on_hand_blocked))
                ) != 0
        )
),

aggregated_weekly_and_movement_data_incremental AS (
    SELECT
        week_ending_date,
        material_id,
        store_number,
        generic_material_id,
        prepack_material_id,
        markdown_status,
        season_code,
        season_year,
        store_category,
        company_code,
        storage_location,
        distribution_channel,
        sales_organization,
        currency,
        base_uom,
        original_retail_price,
        ticket_price,
        net_price,
        ROUND(net_price * SUM(units_on_hand), 2) AS inventory_cost,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * SUM(units_on_hand), 2) AS inventory_retail_price,
        ROUND(net_price * SUM(units_on_hand), 2) AS cost_on_hand,
        ROUND( 
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * SUM(units_on_hand), 2) AS retail_on_hand,
        ROUND(SUM(units_on_hand)) AS units_on_hand,
        ROUND(SUM(total_physical_inventory)) AS total_physical_inventory,
        ROUND(net_price * SUM(units_on_hand), 2) AS total_cost_value,
        ROUND(original_retail_price * SUM(units_on_hand), 2) AS end_of_period_original_amount,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * SUM(units_on_hand), 2) AS end_of_period_retail_value,
        ROUND(net_price * SUM(shipped_not_received_units), 2) AS shipped_not_received_cost,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * SUM(shipped_not_received_units), 2) AS shipped_not_received_retail,
        ROUND(SUM(shipped_not_received_units)) AS shipped_not_received_units,
        ROUND(net_price * SUM(units_on_hand_unrestricted), 2) AS cost_on_hand_unrestricted,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * SUM(units_on_hand_unrestricted), 2) AS retail_on_hand_unrestricted,
        ROUND(SUM(units_on_hand_unrestricted)) AS units_on_hand_unrestricted,
        ROUND(net_price * SUM(units_on_hand_pending), 2) AS cost_on_hand_pending,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * SUM(units_on_hand_pending), 2) AS retail_on_hand_pending,
        ROUND(SUM(units_on_hand_pending)) AS units_on_hand_pending,
        ROUND(net_price * SUM(units_on_hand_blocked), 2) AS cost_on_hand_blocked,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * SUM(units_on_hand_blocked), 2) AS retail_on_hand_blocked,
        ROUND(SUM(units_on_hand_blocked)) AS units_on_hand_blocked,
        ROUND(net_price * SUM(units_on_hand_rework), 2) AS cost_on_hand_rework,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * SUM(units_on_hand_rework), 2) AS retail_on_hand_rework,
        ROUND(SUM(units_on_hand_rework)) AS units_on_hand_rework,
        ROUND(net_price * SUM(prepack_units_on_hand), 2) AS prepack_cost_on_hand,
        ROUND(net_price * SUM(prepack_units_on_hand_unrestricted), 2) AS prepack_cost_on_hand_unrestricted,
        ROUND(net_price * SUM(prepack_units_on_hand_pending), 2) AS prepack_cost_on_hand_pending,
        ROUND(net_price * SUM(prepack_units_on_hand_blocked), 2) AS prepack_cost_on_hand_blocked,
        ROUND(net_price * SUM(prepack_units_on_hand_rework), 2) AS prepack_cost_on_hand_rework,
        ROUND(SUM(prepack_units_on_hand)) AS prepack_units_on_hand,
        ROUND(SUM(prepack_units_on_hand_unrestricted)) AS prepack_units_on_hand_unrestricted,
        ROUND(SUM(prepack_units_on_hand_pending)) AS prepack_units_on_hand_pending,
        ROUND(SUM(prepack_units_on_hand_blocked)) AS prepack_units_on_hand_blocked,
        ROUND(SUM(prepack_units_on_hand_rework)) AS prepack_units_on_hand_rework,
        MAX(last_synced_at) AS last_synced_at
    FROM (
        SELECT
            week_ending_date,
            material_id,
            store_number,
            generic_material_id,
            prepack_material_id,
            markdown_status,
            season_code,
            season_year,
            store_category,
            company_code,
            storage_location,
            distribution_channel,
            sales_organization,
            currency,
            base_uom,
            original_retail_price,
            ROUND(ticket_price, 2) AS ticket_price,
            net_price,
            units_on_hand,
            total_physical_inventory,
            shipped_not_received_units,
            units_on_hand_unrestricted,
            units_on_hand_pending,
            units_on_hand_blocked,
            units_on_hand_rework,
            prepack_units_on_hand,
            prepack_units_on_hand_unrestricted,
            prepack_units_on_hand_pending,
            prepack_units_on_hand_blocked,
            prepack_units_on_hand_rework,
            last_synced_at
        FROM
            filtered_inventory_unit_metrics_for_past_month
        UNION ALL
        SELECT
            week_ending_date,
            material_id,
            store_number,
            generic_material_id,
            prepack_material_id,
            markdown_status,
            season_code,
            season_year,
            store_category,
            company_code,
            storage_location,
            distribution_channel,
            sales_organization,
            currency,
            base_uom,
            original_retail_price,
            ROUND(ticket_price, 2) AS ticket_price,
            net_price,
            units_on_hand,
            total_physical_inventory,
            shipped_not_received_units,
            units_on_hand_unrestricted,
            units_on_hand_pending,
            units_on_hand_blocked,
            units_on_hand_rework,
            prepack_units_on_hand,
            prepack_units_on_hand_unrestricted,
            prepack_units_on_hand_pending,
            prepack_units_on_hand_blocked,
            prepack_units_on_hand_rework,
            last_synced_at
        FROM
            inventory_weekly_prior_week
        UNION ALL
        SELECT
            week_ending_date,
            material_id,
            store_number,
            generic_material_id,
            prepack_material_id,
            markdown_status,
            season_code,
            season_year,
            store_category,
            company_code,
            storage_location,
            distribution_channel,
            sales_organization,
            currency,
            base_uom,
            original_retail_price,
            ROUND(ticket_price, 2) AS ticket_price,
            net_price,
            units_on_hand,
            total_physical_inventory,
            shipped_not_received_units,
            units_on_hand_unrestricted,
            units_on_hand_pending,
            units_on_hand_blocked,
            units_on_hand_rework,
            prepack_units_on_hand,
            prepack_units_on_hand_unrestricted,
            prepack_units_on_hand_pending,
            prepack_units_on_hand_blocked,
            prepack_units_on_hand_rework,
            last_synced_at
        FROM
            inventory_weekly_current_week
    )
    GROUP BY ALL
)
{% endif %}

SELECT
    {{ dbt_utils.generate_surrogate_key([
        'week_ending_date',
        'material_id', 
        'store_number', 
        'prepack_material_id', 
        'markdown_status',
        'season_code',
        'season_year',
        'distribution_channel',
        'original_retail_price',
        'ticket_price',
        'net_price']) }} AS pk,
    {{ dbt_utils.star(from=ref('stg_edw__t_inventory_weekly'), except=['pk', 'updated_at']) }},
    last_synced_at,
    CURRENT_TIMESTAMP() AS updated_at
FROM
{% if is_incremental() %}
    aggregated_weekly_and_movement_data_incremental
{% else %}
    inventory_weekly_past_data_full_backfill
{% endif %}
