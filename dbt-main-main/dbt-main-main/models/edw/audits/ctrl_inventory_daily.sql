{{
    config(
        enabled = false
    )

}}

--devnote ash_tri: 02/06/2026: if it fails when enabling, start investigating from nulliff functions in stg_sap__mara for fields used as join keys in inventory


{% set old_inventory_daily %}
WITH old_inventory_daily AS (
    SELECT 
        material_id || ':' ||
        store_number || ':' ||
        prepack_material_id || ':' ||
        markdown_status || ':' ||
        season_code || ':' ||
        season_year || ':' ||
        distribution_channel AS pk,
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
        inventory_cost,
        inventory_retail_price,
        cost_on_hand,
        retail_on_hand,
        units_on_hand,
        total_physical_inventory,    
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
        prepack_units_on_hand,
        -- prepack_cost_on_hand_unrestricted,  -- this column is wrong in the old daily table
        prepack_cost_on_hand_pending,
        prepack_cost_on_hand_blocked,
        prepack_cost_on_hand_rework,
        -- prepack_units_on_hand_unrestricted,  -- this column is wrong in the old daily table
        prepack_units_on_hand_pending,
        prepack_units_on_hand_blocked,
        prepack_units_on_hand_rework    
    FROM 
        {{ ref('stg_edw__t_inventory_daily') }} AS inv
    WHERE
        -- We only want to include rows where all postings for each material / store
        -- are from a certain year (e.g. 2024) onwards so that aggregated metrics are complete
        EXISTS (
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
)

SELECT * FROM old_inventory_daily
{% endset %}

{% set new_inventory_daily %}
WITH new_inventory_daily AS (
    SELECT
        material_id || ':' ||
        store_number || ':' ||
        prepack_material_id || ':' ||
        markdown_status || ':' ||
        season_code || ':' ||
        season_year || ':' ||
        distribution_channel AS pk,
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
        inventory_cost,
        inventory_retail_price,
        cost_on_hand,
        retail_on_hand,
        units_on_hand,
        total_physical_inventory,    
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
        prepack_units_on_hand,
        -- prepack_cost_on_hand_unrestricted,  -- this column is wrong in the old daily table
        prepack_cost_on_hand_pending,
        prepack_cost_on_hand_blocked,
        prepack_cost_on_hand_rework,
        -- prepack_units_on_hand_unrestricted,  -- this column is wrong in the old daily table
        prepack_units_on_hand_pending,
        prepack_units_on_hand_blocked,
        prepack_units_on_hand_rework    
    FROM
        {{ ref('inventory_daily') }}
)

SELECT * FROM new_inventory_daily
{% endset %}

{{ 
    compare_queries_with_variance(
        a_query = old_inventory_daily,
        b_query = new_inventory_daily,
        primary_key = "PK",
        variance_columns={
            "original_retail_price": 1.5,
            "ticket_price": 1.5,
            "net_price": 1.5,
            "inventory_cost": 1.5,
            "inventory_retail_price": 1.5,
            "cost_on_hand": 1.5,
            "retail_on_hand": 1.5,
            "total_cost_value": 1.5,
            "end_of_period_original_amount": 1.5,
            "end_of_period_retail_value": 1.5,
            "shipped_not_received_cost": 1.5,
            "shipped_not_received_retail": 1.5,
            "cost_on_hand_unrestricted": 1.5,
            "retail_on_hand_unrestricted": 1.5,
            "cost_on_hand_pending": 1.5,
            "retail_on_hand_pending": 1.5,
            "cost_on_hand_blocked": 1.5,
            "retail_on_hand_blocked": 1.5,
            "cost_on_hand_rework": 1.5,
            "retail_on_hand_rework": 1.5,
            "prepack_cost_on_hand": 1.5,
            "prepack_cost_on_hand_pending": 1.5,
            "prepack_cost_on_hand_blocked": 1.5,
            "prepack_cost_on_hand_rework": 1.5
        }
    ) 
}}
