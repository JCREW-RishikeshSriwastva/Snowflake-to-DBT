{{
    config(
        materialized="incremental",
        unique_key="pk",
        incremental_strategy="merge",
        on_schema_change="sync_all_columns",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH int_pricing__extend_mbew_attributes AS (
    SELECT
        material_id,
        store_number,
        unit_cost
    FROM
        {{ ref('int_pricing__extend_mbew_attributes') }}
),

inventory_movements_for_past_month AS (
    SELECT DISTINCT
        material_id,
        store_number
    FROM
        {{ ref('int_inventory__add_pricing_attributes') }}
    WHERE
        document_posting_date >= NEXT_DAY(DATEADD(DAY, -34, CURRENT_DATE), 'sa')
    {% if not is_incremental() %}
        UNION
        SELECT DISTINCT
            material_id,
            store_number
        FROM
            {{ ref('stg_edw__t_inventory_weekly') }}
        WHERE
            week_ending_date >= PREVIOUS_DAY(DATEADD(DAY, -7, CURRENT_DATE), 'sa')
    {% endif %}
),

inventory_weekly_pricing_attributes AS (
    SELECT
    {{ dbt_utils.generate_surrogate_key([
        'inv.material_id',
        'inv.store_number']) }} AS pk,
        inv.material_id,
        inv.store_number,
        mbew.unit_cost,
        CURRENT_TIMESTAMP() AS updated_at
    FROM
        inventory_movements_for_past_month AS inv
    INNER JOIN
        int_pricing__extend_mbew_attributes AS mbew
        ON inv.material_id = mbew.material_id
            AND inv.store_number = mbew.store_number
)

SELECT * FROM inventory_weekly_pricing_attributes
