{{
    config(
        enabled = false
    )

}}

--devnote ash_tri: 02/06/2026: if it fails when enabling, start investigating from nulliff functions in stg_sap__mara for fields used as join keys in inventory


{% set old_inventory_weekly %}
WITH old_inventory_weekly AS (
    SELECT 
        week_ending_date || ':' ||
        material_id || ':' ||
        store_number || ':' ||
        prepack_material_id || ':' ||
        markdown_status || ':' ||
        season_code || ':' ||
        season_year || ':' ||
        distribution_channel || ':' ||
        original_retail_price || ':' ||
        net_price AS pk,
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
        prepack_cost_on_hand_unrestricted,
        prepack_cost_on_hand_pending,
        prepack_cost_on_hand_blocked,
        prepack_cost_on_hand_rework,
        prepack_units_on_hand_unrestricted,
        prepack_units_on_hand_pending,
        prepack_units_on_hand_blocked,
        prepack_units_on_hand_rework    
    FROM 
        {{ ref('stg_edw__t_inventory_weekly') }}
    WHERE
        week_ending_date >= DATEADD(DAY, -34, CURRENT_DATE)  -- check most recent 5 weeks
)

SELECT * FROM old_inventory_weekly
{% endset %}

{% set new_inventory_weekly %}
WITH new_inventory_weekly AS (
    SELECT
        week_ending_date || ':' ||
        material_id || ':' ||
        store_number || ':' ||
        prepack_material_id || ':' ||
        markdown_status || ':' ||
        season_code || ':' ||
        season_year || ':' ||
        distribution_channel || ':' ||
        original_retail_price || ':' ||
        net_price AS pk,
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
        prepack_cost_on_hand_unrestricted,
        prepack_cost_on_hand_pending,
        prepack_cost_on_hand_blocked,
        prepack_cost_on_hand_rework,
        prepack_units_on_hand_unrestricted,
        prepack_units_on_hand_pending,
        prepack_units_on_hand_blocked,
        prepack_units_on_hand_rework    
    FROM
        {{ ref('inventory_weekly') }}
    WHERE
        week_ending_date >= DATEADD(DAY, -34, CURRENT_DATE)  -- check most recent 5 weeks
)

SELECT * FROM new_inventory_weekly
{% endset %}

{{ 
    compare_queries_with_variance(
        a_query = old_inventory_weekly,
        b_query = new_inventory_weekly,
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
            "prepack_cost_on_hand_unrestricted": 1.5,
            "prepack_cost_on_hand_pending": 1.5,
            "prepack_cost_on_hand_blocked": 1.5,
            "prepack_cost_on_hand_rework": 1.5
        }
    ) 
}}
