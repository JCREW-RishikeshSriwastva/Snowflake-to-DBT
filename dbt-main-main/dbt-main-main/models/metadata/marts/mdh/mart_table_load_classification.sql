/*
    Measure #2: how is each in-scope table actually loaded.

    Classification works off the share of *load* events (MERGE, COPY, INSERT,
    UPDATE, CTAS) rather than raw counts, because clearing operations run alongside
    loads rather than competing with them. T_CV_ZSD_MAP is the case that forces
    this: it runs 34 MERGEs and 34 DELETEs in a 30 day window, so a rule that asks
    for "merges and no other write type" would send a textbook incremental merge
    to mixed_needs_review.

    load_mechanism carries a sixth value the original spec did not have,
    append_only, for tables that are written to but never cleared. Folding those
    into truncate_and_load would be wrong, and folding them into
    mixed_needs_review would hide a pattern that is perfectly well understood.

    load_pattern_detail is the finer-grained read for anyone who needs it, and
    classification_confidence exposes how dominant the winning mechanism was so
    borderline tables can be found and reviewed by hand.
*/

{% set lookback_days = var('bw_decom_write_lookback_days') %}
{% set threshold = var('bw_decom_dominant_share_threshold') %}

WITH scope AS (
    SELECT * FROM {{ ref('int_mdh__decom_scope') }}
),

write_events AS (
    SELECT * FROM {{ ref('int_mdh__table_write_events') }}
    WHERE query_start_time >= DATEADD('day', -{{ lookback_days }}, CURRENT_TIMESTAMP())
),

event_counts AS (
    SELECT
        fqn,
        COUNT(*) AS write_events,
        COUNT_IF(query_type = 'MERGE') AS merge_events,
        COUNT_IF(query_type = 'COPY') AS copy_events,
        COUNT_IF(query_type = 'INSERT') AS insert_events,
        COUNT_IF(query_type = 'UPDATE') AS update_events,
        COUNT_IF(query_type = 'CREATE_TABLE_AS_SELECT') AS ctas_events,
        COUNT_IF(query_type = 'TRUNCATE_TABLE') AS truncate_events,
        COUNT_IF(query_type = 'DELETE') AS delete_events,
        COUNT_IF(write_event_category = 'load') AS load_events,
        COUNT_IF(write_event_category = 'clear') AS clear_events,
        COUNT_IF(write_event_category = 'structural') AS structural_events,
        COUNT(DISTINCT user_name) AS distinct_writing_users,
        MIN(query_start_time) AS first_write_at,
        MAX(query_start_time) AS last_write_at
    FROM write_events
    GROUP BY fqn
),

swap_events AS (
    SELECT
        fqn,
        COUNT(*) AS swap_events,
        MAX(swap_target_fqn) AS swap_counterparty_fqn,
        MAX(query_start_time) AS last_swap_at
    FROM {{ ref('int_mdh__table_ddl_events') }}
    WHERE is_swap
      AND query_start_time >= DATEADD('day', -{{ lookback_days }}, CURRENT_TIMESTAMP())
    GROUP BY fqn
),

shares AS (
    SELECT
        e.*,
        DIV0(e.merge_events, e.load_events) AS merge_share_of_loads,
        DIV0(
            e.copy_events + e.insert_events + e.ctas_events, e.load_events
        ) AS append_share_of_loads
    FROM event_counts AS e
),

final AS (
    SELECT
        s.fqn,
        s.business_area,
        s.is_decom_in_scope,
        s.object_type,
        s.exists_in_snowflake,
        COALESCE(e.write_events, 0) AS write_events,
        COALESCE(e.load_events, 0) AS load_events,
        COALESCE(e.clear_events, 0) AS clear_events,
        COALESCE(e.structural_events, 0) AS structural_events,
        COALESCE(e.merge_events, 0) AS merge_events,
        COALESCE(e.copy_events, 0) AS copy_events,
        COALESCE(e.insert_events, 0) AS insert_events,
        COALESCE(e.update_events, 0) AS update_events,
        COALESCE(e.ctas_events, 0) AS ctas_events,
        COALESCE(e.truncate_events, 0) AS truncate_events,
        COALESCE(e.delete_events, 0) AS delete_events,
        COALESCE(sw.swap_events, 0) AS swap_events,
        sw.swap_counterparty_fqn,
        COALESCE(e.distinct_writing_users, 0) AS distinct_writing_users,
        e.first_write_at,
        e.last_write_at,
        -- A clean truncate-and-load pairs one clear with one load. Far from 1.0
        -- means the pairing assumption does not hold and the table needs a look.
        DIV0(e.truncate_events, e.copy_events) AS truncate_to_copy_ratio,
        CASE
            WHEN COALESCE(sw.swap_events, 0) > 0 THEN 'stage_and_swap'
            WHEN COALESCE(e.write_events, 0) = 0 THEN 'static_or_reference'
            -- A bare CREATE_TABLE with no data behind it is not an ambiguous load
            -- mechanism, it is an unloaded table. Across EDW.ANALYTICS this is 92
            -- objects, all of which would otherwise sit in mixed_needs_review and
            -- swamp the handful of tables that genuinely need a human to look.
            WHEN COALESCE(e.load_events, 0) = 0 AND COALESCE(e.clear_events, 0) = 0
                THEN 'static_or_reference'
            WHEN COALESCE(e.load_events, 0) = 0 THEN 'mixed_needs_review'
            WHEN e.merge_share_of_loads >= {{ threshold }} THEN 'incremental_merge'
            WHEN e.append_share_of_loads >= {{ threshold }} AND e.clear_events > 0
                THEN 'truncate_and_load'
            WHEN e.append_share_of_loads >= {{ threshold }} THEN 'append_only'
            ELSE 'mixed_needs_review'
        END AS load_mechanism,
        CASE
            WHEN COALESCE(sw.swap_events, 0) > 0 THEN 'stage_and_swap'
            WHEN COALESCE(e.write_events, 0) = 0 THEN 'no_write_activity'
            WHEN COALESCE(e.load_events, 0) = 0 AND COALESCE(e.clear_events, 0) = 0
                THEN 'structural_events_only'
            WHEN COALESCE(e.load_events, 0) = 0 THEN 'cleared_but_never_loaded'
            WHEN e.merge_events > 0 AND e.delete_events > 0 THEN 'delete_then_merge'
            WHEN e.merge_events > 0 AND e.truncate_events > 0 THEN 'truncate_then_merge'
            WHEN e.merge_events > 0 THEN 'merge_only'
            WHEN e.truncate_events > 0 AND e.copy_events > 0 THEN 'truncate_then_copy'
            WHEN e.truncate_events > 0 AND e.insert_events > 0 THEN 'truncate_then_insert'
            WHEN e.delete_events > 0 AND (e.copy_events + e.insert_events) > 0
                THEN 'delete_then_insert'
            WHEN e.copy_events > 0 THEN 'copy_append'
            WHEN e.insert_events > 0 THEN 'insert_append'
            WHEN e.ctas_events > 0 THEN 'create_table_as_select'
            ELSE 'other'
        END AS load_pattern_detail,
        GREATEST(
            COALESCE(e.merge_share_of_loads, 0),
            COALESCE(e.append_share_of_loads, 0)
        ) AS classification_confidence,
        {{ lookback_days }} AS lookback_days
    FROM scope AS s
    LEFT JOIN shares AS e
        ON e.fqn = s.fqn
    LEFT JOIN swap_events AS sw
        ON sw.fqn = s.fqn
)

SELECT * FROM final
