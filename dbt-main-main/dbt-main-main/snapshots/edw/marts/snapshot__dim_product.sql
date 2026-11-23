{% snapshot snapshot__dim_product %}

{{
    config(
      unique_key= 'product_key',
      strategy= 'check',
      check_cols = 'all',
      hard_deletes = 'invalidate'
    )
}}

-- last_synced_at and updated_at are excluded from the snapshot via the `except` arg below:
--   - updated_at is CURRENT_TIMESTAMP() in dim_product, so it changes every run and would
--     create a spurious SCD version of every product on every snapshot run.
--   - last_synced_at reflects upstream sync time, not a business change to product attributes.
-- Discipline: any new non-business/derived column added to dim_product must also be added here, or it
--   will silently mint spurious SCD versions on every run.
SELECT
    {{ dbt_utils.star(from=ref('dim_product'), except=['last_synced_at', 'updated_at']) }}
FROM {{ ref('dim_product') }}

{% endsnapshot %}
