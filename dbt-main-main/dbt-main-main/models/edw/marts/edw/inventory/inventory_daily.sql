{{
    config(
        materialized="table",
        unique_key="pk"
    )
}}

WITH inventory_attributes AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_latest_prices')) }}
    FROM
        {{ ref('int_inventory__add_latest_prices') }} AS inv
    WHERE
        inv.last_synced_at < CONCAT(CURRENT_DATE, ' 06:00:00')  -- ignore activity after today's load
        -- this filter is needed until we backfill all movements so that we only 
        -- consider movements that started in the years for which we have movements
        AND EXISTS (
            SELECT
                material_id,
                store_number,
                MIN(document_posting_date) AS document_posting_date
            FROM
                {{ ref('stg_edw__t_inventory_movement') }}
            WHERE
                material_id = inv.material_id
                AND store_number = inv.store_number
            GROUP BY
                material_id,
                store_number
            HAVING
                MIN(document_posting_date) >= '{{ var('inventory_start_year') }}-01-01'
        )
),

int_inventory__get_weekly_pricing_attributes AS (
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
        article_status,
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
        article_status,
        rate
    FROM
        {{ ref('stg_edwprd__fct_prc_str') }}
    WHERE
        condition_type = 'VKP0'
),

calculate_inventory_daily_unit_metrics AS (
    SELECT
        inv.client_id,
        inv.material_id,
        inv.store_number,
        inv.generic_material_id,
        inv.prepack_material_id,
        inv.store_category,
        inv.company_code,
        inv.distribution_channel,
        inv.sales_organization,
        inv.currency,
        inv.base_uom,
        inv.is_prepack_sku,
        {{ get_markdown_status('inv.markdown_status', 'pricing_store.markdown_status', 'pricing_channel.markdown_status') }} AS markdown_status,
        MAX(COALESCE(pricing_store.article_status, pricing_channel.article_status, inv.article_status)) AS article_status,  -- get the non-empty status to match grain of old daily table
        COALESCE(mara.season_code, inv.season_code) AS season_code,
        COALESCE(mara.season_year, inv.season_year) AS season_year,
        CASE
            WHEN inv.storage_location = ''
                THEN 'MAIN'
            ELSE inv.storage_location
        END AS storage_location,
        inv.latest_original_retail_price AS original_retail_price,
        CAST(COALESCE(pricing_store.rate, pricing_channel.rate, inv.latest_ticket_price) AS NUMBER(38,2)) AS ticket_price,
        wpa.unit_cost AS net_price,
        SUM(
            CASE
                WHEN inv.material_category = '02'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS units_on_hand,
        SUM(
            CASE
                WHEN inv.material_category = '02'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS total_physical_inventory,
        SUM(
            CASE
                WHEN inv.material_category = '02' AND inv.stock_type = 'H'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS shipped_not_received_units,
        SUM(
            CASE
                WHEN inv.material_category = '02' AND inv.stock_type = 'A'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS units_on_hand_unrestricted,
        SUM(
            CASE
                WHEN inv.material_category = '02' AND inv.stock_type = 'B'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS units_on_hand_pending,
        SUM(
            CASE
                WHEN inv.material_category = '02' AND inv.stock_type = 'D'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS units_on_hand_blocked,
        SUM(
            CASE
                WHEN inv.material_category = '02' AND inv.stock_type = 'T'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS units_on_hand_rework,
        SUM(
            CASE
                WHEN inv.material_category = '11'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS prepack_units_on_hand,
        SUM(
            CASE
                WHEN inv.material_category = '11' AND inv.stock_type = 'A'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS prepack_units_on_hand_unrestricted,
        SUM(
            CASE
                WHEN inv.material_category = '11' AND inv.stock_type = 'B'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS prepack_units_on_hand_pending,
        SUM(
            CASE
                WHEN inv.material_category = '11' AND inv.stock_type = 'D'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS prepack_units_on_hand_blocked,
        SUM(
            CASE
                WHEN inv.material_category = '11' AND inv.stock_type = 'T'
                    THEN inv.stock_quantity
                ELSE 0
            END
        ) AS prepack_units_on_hand_rework,
        DATEADD(DAY, -1, CURRENT_DATE) AS calendar_date,
        MAX(inv.created_at) AS created_at,
        MAX(inv.last_synced_at) AS last_synced_at
    FROM
        inventory_attributes AS inv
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
            AND DATEADD(DAY, -1, CURRENT_DATE) BETWEEN pricing_channel.valid_from AND pricing_channel.valid_to
    LEFT JOIN pricing_store
        ON inv.sales_organization = pricing_store.sales_organization
            AND inv.distribution_channel = pricing_store.distribution_channel
            AND inv.store_number = pricing_store.store_number
            AND inv.material_id = pricing_store.material_id
            AND DATEADD(DAY, -1, CURRENT_DATE) BETWEEN pricing_store.valid_from AND pricing_store.valid_to
    GROUP BY ALL
),

calculate_inventory_daily_other_metrics AS (
    SELECT
        client_id,
        material_id,
        store_number,
        generic_material_id,
        prepack_material_id,
        markdown_status,
        article_status,
        season_code,
        season_year,
        store_category,
        company_code,
        storage_location,
        distribution_channel,
        sales_organization,
        currency,
        base_uom,
        is_prepack_sku,
        original_retail_price,
        ticket_price,
        net_price,
        calendar_date,
        created_at,
        last_synced_at,
        ROUND(units_on_hand) AS units_on_hand,
        ROUND(total_physical_inventory) AS total_physical_inventory,
        ROUND(net_price * units_on_hand, 2) AS inventory_cost,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * units_on_hand, 2
        ) AS inventory_retail_price,
        ROUND(net_price * units_on_hand, 2) AS cost_on_hand,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * units_on_hand, 2
        ) AS retail_on_hand,
        ROUND(net_price * units_on_hand, 2) AS total_cost_value,
        ROUND(original_retail_price * units_on_hand, 2) AS end_of_period_original_amount,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * units_on_hand, 2
        ) AS end_of_period_retail_value,
        ROUND(net_price * shipped_not_received_units, 2) AS shipped_not_received_cost,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * shipped_not_received_units, 2
        ) AS shipped_not_received_retail,
        ROUND(shipped_not_received_units) AS shipped_not_received_units,
        ROUND(net_price * units_on_hand_unrestricted, 2) AS cost_on_hand_unrestricted,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * units_on_hand_unrestricted, 2
        ) AS retail_on_hand_unrestricted,
        ROUND(units_on_hand_unrestricted) AS units_on_hand_unrestricted,
        ROUND(net_price * units_on_hand_pending, 2) AS cost_on_hand_pending,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * units_on_hand_pending, 2
        ) AS retail_on_hand_pending,
        ROUND(units_on_hand_pending) AS units_on_hand_pending,
        ROUND(net_price * units_on_hand_blocked, 2) AS cost_on_hand_blocked,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * units_on_hand_blocked, 2
        ) AS retail_on_hand_blocked,
        ROUND(units_on_hand_blocked) AS units_on_hand_blocked,
        ROUND(net_price * units_on_hand_rework, 2) AS cost_on_hand_rework,
        ROUND(
            CASE
                WHEN markdown_status = 'M'
                    THEN ticket_price
                ELSE original_retail_price
            END * units_on_hand_rework, 2
        ) AS retail_on_hand_rework,
        ROUND(units_on_hand_rework) AS units_on_hand_rework,
        ROUND(net_price * prepack_units_on_hand, 2) AS prepack_cost_on_hand,
        ROUND(net_price * prepack_units_on_hand_unrestricted, 2) AS prepack_cost_on_hand_unrestricted,
        ROUND(net_price * prepack_units_on_hand_pending, 2) AS prepack_cost_on_hand_pending,
        ROUND(net_price * prepack_units_on_hand_blocked, 2) AS prepack_cost_on_hand_blocked,
        ROUND(net_price * prepack_units_on_hand_rework, 2) AS prepack_cost_on_hand_rework,
        ROUND(prepack_units_on_hand) AS prepack_units_on_hand,
        ROUND(prepack_units_on_hand_unrestricted) AS prepack_units_on_hand_unrestricted,
        ROUND(prepack_units_on_hand_pending) AS prepack_units_on_hand_pending,
        ROUND(prepack_units_on_hand_blocked) AS prepack_units_on_hand_blocked,
        ROUND(prepack_units_on_hand_rework) AS prepack_units_on_hand_rework
    FROM
        calculate_inventory_daily_unit_metrics
    WHERE
        inventory_cost != 0
        OR inventory_retail_price != 0
        OR total_cost_value != 0
        OR end_of_period_original_amount != 0
        OR end_of_period_retail_value != 0
        OR cost_on_hand != 0
        OR retail_on_hand != 0
        OR units_on_hand != 0
        OR shipped_not_received_cost != 0
        OR shipped_not_received_retail != 0
        OR shipped_not_received_units != 0
        OR cost_on_hand_unrestricted != 0
        OR retail_on_hand_unrestricted != 0
        OR units_on_hand_unrestricted != 0
        OR cost_on_hand_pending != 0
        OR retail_on_hand_pending != 0
        OR units_on_hand_pending != 0
        OR cost_on_hand_blocked != 0
        OR retail_on_hand_blocked != 0
        OR units_on_hand_blocked != 0
        OR cost_on_hand_rework != 0
        OR retail_on_hand_rework != 0
        OR units_on_hand_rework != 0
        OR prepack_cost_on_hand != 0
        OR prepack_units_on_hand != 0
        OR prepack_cost_on_hand_unrestricted != 0
        OR prepack_cost_on_hand_pending != 0
        OR prepack_cost_on_hand_blocked != 0
        OR prepack_cost_on_hand_rework != 0
        OR prepack_units_on_hand_unrestricted != 0
        OR prepack_units_on_hand_pending != 0
        OR prepack_units_on_hand_blocked != 0
        OR prepack_units_on_hand_rework != 0
)

SELECT
    {{ dbt_utils.generate_surrogate_key([
        'client_id', 
        'material_id', 
        'store_number', 
        'prepack_material_id', 
        'markdown_status',
        'season_code',
        'season_year',
        'distribution_channel',
        'net_price']) }} AS pk,
    client_id,
    material_id,
    store_number,
    generic_material_id,
    prepack_material_id,
    markdown_status,
    article_status,
    season_code,
    season_year,
    store_category,
    company_code,
    storage_location,
    distribution_channel,
    sales_organization,
    currency,
    base_uom,
    is_prepack_sku,
    original_retail_price,
    ticket_price,
    net_price,
    units_on_hand,
    total_physical_inventory,
    inventory_cost,
    inventory_retail_price,
    cost_on_hand,
    retail_on_hand,
    total_cost_value,
    end_of_period_original_amount,
    end_of_period_retail_value,
    shipped_not_received_cost,
    shipped_not_received_retail,
    shipped_not_received_units,
    cost_on_hand_unrestricted,
    retail_on_hand_unrestricted,
    units_on_hand_unrestricted,
    cost_on_hand_pending,
    retail_on_hand_pending,
    units_on_hand_pending,
    cost_on_hand_blocked,
    retail_on_hand_blocked,
    units_on_hand_blocked,
    cost_on_hand_rework,
    retail_on_hand_rework,
    units_on_hand_rework,
    prepack_cost_on_hand,
    prepack_cost_on_hand_unrestricted,
    prepack_cost_on_hand_pending,
    prepack_cost_on_hand_blocked,
    prepack_cost_on_hand_rework,
    prepack_units_on_hand,
    prepack_units_on_hand_unrestricted,
    prepack_units_on_hand_pending,
    prepack_units_on_hand_blocked,
    prepack_units_on_hand_rework,
    calendar_date,
    created_at,
    last_synced_at,
    CURRENT_TIMESTAMP() AS updated_at
FROM
    calculate_inventory_daily_other_metrics
