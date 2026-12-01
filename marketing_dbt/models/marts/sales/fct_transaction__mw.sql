{#-
    Madewell transaction fact (replaces USP_POPULATE_ADHOC_TRANSACTION_MW -> RPT."Adhoc_Transaction_MW").
    Incremental delete+insert on load_key, same reload rules as fct_transaction__jc
    (var('transaction_lookback_days') look-back; customer-only rows replaced as one batch).
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='load_key',
        on_schema_change='append_new_columns',
        cluster_by=['transaction_date']
    )
}}

-- Grain: one row per transaction x product x promo message x price type x line attributes (Part 1),
-- plus one row per new loyalty member without fact-window transactions (Part 2).
with -- Orders that redeemed at least one purchase reward (CTE CTE_Rewards in Adhoc_Transaction_MW.sql).
-- Grain: one row per order_id.
order_rewards as (

    select distinct e.order_id
    from {{ ref('stg_loyalty_mw__events') }} as e,
        lateral split_to_table(e.reward_code, ',') as t
    where e.order_id is not null
      and e.reward_code is not null
      and e.type = 'purchase'

),

promo_transactions as (

    select t.*
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t
    inner join {{ ref('int_calendar__enriched') }} as c
        on c.date = to_date(t.transactiontimestamp)
    -- One-year buffer, as legacy (FY2023 here vs FY2024 in the fact): the fact filters on transactiondate, this on
    -- the timestamp date, so a line can sit in different fiscal years and must not be dropped by the inner join.
    where c.fiscal_year >= {{ var('marketing_fact_start_fiscal_year') }} - 1

),

messages as (

    select * from {{ ref('stg_cdp_mw__transactionitemmessagexref') }}

),

promo_lines as (

    select
        t.sourcetransactionitemnumber,
        t.transactionid,
        m.messageid,
        count(m.messageid) over (partition by t.sourcetransactionitemnumber, t.transactionid) as promo_message_count,
        t.salerevenue,
        t.quantity,
        t.costbasis,
        t.shippingcost,
        t.othercost,
        t.otherrevenue,
        t.discount,
        t.c_loyaltypointsredeemed,
        t.c_loyaltypointsearned,
        t.shippingrevenue
    from promo_transactions as t
    left join messages as m
        on m.sourcetransactionitemnumber = t.sourcetransactionitemnumber

),

-- Transaction line measures split evenly across the promo messages on the line (CTE promo_code in Adhoc_Transaction_MW.sql).
-- Grain: one row per transaction item x promo message (one row with messageid NULL when the line has no promo).
-- Promo allocation window starts one fiscal year before the fact window (legacy: FY2023 vs FY2024),
-- because this model filters on the timestamp date and the fact on transactiondate.
promo_allocated_lines as (

    select
        sourcetransactionitemnumber,
        transactionid,
        messageid,
        promo_message_count,
        iff(messageid is not null, salerevenue / promo_message_count, salerevenue) as p_salerevenue,
        iff(messageid is not null, quantity / promo_message_count, quantity) as p_quantity,
        iff(messageid is not null, costbasis / promo_message_count, costbasis) as p_costbasis,
        iff(messageid is not null, shippingcost / promo_message_count, shippingcost) as p_shippingcost,
        iff(messageid is not null, othercost / promo_message_count, othercost) as p_othercost,
        -- Legacy match (deployed procedure is the source of truth): when a promo message exists the procedure divides a
        -- DIFFERENT measure than the one it names (copy-paste in USP_POPULATE_ADHOC_TRANSACTION_MW):
        -- OTHERREVENUE <- QUANTITY, DISCOUNT <- COSTBASIS, LOYALTYPOINTSREDEEMED / LOYALTYPOINTSEARNED <- SHIPPINGCOST,
        -- SHIPPINGREVENUE <- OTHERCOST. Reproduced exactly; without a message each column keeps its own value.
        iff(messageid is not null, quantity / promo_message_count, otherrevenue) as p_otherrevenue,
        iff(messageid is not null, costbasis / promo_message_count, discount) as p_discount,
        iff(messageid is not null, shippingcost / promo_message_count, c_loyaltypointsredeemed) as pc_loyaltypointsredeemed,
        iff(messageid is not null, shippingcost / promo_message_count, c_loyaltypointsearned) as pc_loyaltypointsearned,
        iff(messageid is not null, othercost / promo_message_count, shippingrevenue) as p_shippingrevenue
    from promo_lines

),

calendar as (

    select * from {{ ref('int_calendar__enriched') }}

),

keys as (

    select mastercustomerid, customer_id from {{ ref('dim_master_customer_key') }} where source = 1

),

customers as (

    select
        cs.mastercustomerid,
        cs.buyeridentification,
        cs.email,
        cs.c_employeeflag,
        cs.c_employeestartdate,
        cs.c_employeeenddate,
        ls.loyalty_signup_channel_code,
        ls.loyalty_signup_date
    from {{ ref('stg_cdp_mw__customersummary') }} as cs
    left join {{ ref('int_customer_loyalty_signups_mw__deduplicated') }} as ls
        on ls.mastercustomerid = cs.mastercustomerid

),

signup_range as (

    select
        k.customer_id as master_customer_key,
        min(to_number(to_char(c.c_loyaltysignupdate, 'YYYYMMDD'))) as min_loyalty_signup_date,
        max(to_number(to_char(c.c_loyaltysignupdate, 'YYYYMMDD'))) as max_loyalty_signup_date
    from {{ ref('stg_cdp_mw__mastercustomer') }} as mc
    left join {{ ref('stg_cdp_mw__customer') }} as c
        on c.id = mc.customerid
    inner join keys as k
        on k.mastercustomerid = mc.mastercustomerid
    where mc.mastercustomerid <> '-1'
    group by k.customer_id

),

transactions as (

    select
        t.*,
        c.id as transaction_date_key,
        -- Legacy match: the MW procedure compares the TRANSACTION ID (TS.ID, text) with the string '20230528' for the
        -- channel-rule cut-over (not the date key as J.Crew does); reproduced exactly.
        {{ classify_marketing_channel('t.id', 't.', cutover="'" ~ var('channel_rule_cutover_date_id') ~ "'") }}
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t
    inner join calendar as c
        on c.date = date(t.transactiondate)
    where c.fiscal_year >= {{ var('marketing_fact_start_fiscal_year') }}
      -- Legacy match: the MW procedure has no upper date bound, so today's partial day is loaded too.
    {% if is_incremental() %}
      and to_date(t.transactiondate) >= (
          select dateadd(day, -{{ var('transaction_lookback_days') }},
                         coalesce(to_date(to_char(max(transaction_date)), 'YYYYMMDD'), '1900-01-01'::date))
          from {{ this }}
      )
    {% endif %}

),

zip_dma as (

    select distinct zip from {{ ref('stg_ds_dev_joan__zip_dma_cell') }}

),

lines as (

    select
        pcd.messageid as promo_code,
        md5(t.mastercustomerid || t.transactiondate) as loyalty_key,
        to_number(to_varchar(t.transactiondate, 'YYYYMMDD')) as transaction_date,
        t.organizationid as organization_id,
        -- Legacy hashed the left-joined (blank) attributes when the product is missing; same constant key here.
        coalesce(p.product_hash, {{ legacy_hash_key(['null', 'null', 'null', "'No'", 'null', 'null', 'null', 'null', 'null', 'null', 'null', 'null', 'null', 'null', 'null', 'null', 'null', 'null'], trailing='') }}) as product_id,
        t.transactionid as transaction_id,
        case t.c_fpmditem when 'F' then 'Full Price' when 'P' then 'Promotion' when 'M' then 'Markdown' end as price_type,
        k.customer_id as master_customer_key,
        sum(pcd.p_salerevenue) as sale_revenue,
        sum(pcd.p_otherrevenue) as other_revenue,
        sum(pcd.p_discount) as discount,
        sum(pcd.p_othercost) as other_cost,
        sum(pcd.p_shippingcost) as shipping_cost,
        sum(pcd.p_quantity) as quantity,
        sum(pcd.p_costbasis) as cost_basis,
        sum(pcd.pc_loyaltypointsredeemed) as loyalty_points_redeemed,
        sum(pcd.pc_loyaltypointsearned) as loyalty_points_earned,
        sum(pcd.p_shippingrevenue) as shipping_revenue,
        -- Semi-additive (D32): each promo row carries the full line value; do not sum across promo_id.
        sum(t.salerevenue) as promo_sale_revenue,
        sum(t.otherrevenue) as promo_other_revenue,
        sum(t.discount) as promo_discount,
        sum(t.othercost) as promo_other_cost,
        sum(t.shippingcost) as promo_shipping_cost,
        sum(t.quantity) as promo_quantity,
        sum(t.costbasis) as promo_cost_basis,
        sum(t.c_loyaltypointsredeemed) as promo_loyalty_points_redeemed,
        sum(t.c_loyaltypointsearned) as promo_loyalty_points_earned,
        {{ legacy_hash_key(['t.c_statustype', 't.c_statustypefm', 't.c_statustypefq', 't.c_statustypefy']) }} as hash_key_status_type,
        {{ legacy_hash_key(['t.c_loyaltyflag', 't.c_loyaltypointsredeemedflag', 't.c_loyaltytier', 't.c_offersposcodes', 't.c_offersredeemed', 't.c_offersredeemedflag', 't.c_rewardscodes', 't.c_rewardsredeemed', 't.c_rewardsredeemedflag'], trailing='MW') }} as hash_key_loyalty,
        {{ legacy_hash_key(['t.subtype', 't.c_directreturnstore', 't.c_devicetype']) }} as hash_key_transaction_attributes,
        t.mkt_source,
        t.mkt_channel,
        t.mkt_channel_type,
        t.mkt_channel_sub_type,
        t.mkt_initiative,
        t.mkt_source_initiative,
        t.mkt_campaign,
        {{ loyalty_tier_code('csu.loyalty_tier', 'mw') }} as loyalty_tier_week_code,
        {{ loyalty_tier_code('csu.loyalty_tier_month', 'mw') }} as loyalty_tier_month_code,
        {{ loyalty_tier_code('csu.loyalty_tier_quarter', 'mw') }} as loyalty_tier_quarter_code,
        {{ loyalty_tier_code('csu.loyalty_tier_year', 'mw') }} as loyalty_tier_year_code,
        {{ loyalty_tier_code('csu.loyalty_tier_year_ly', 'mw') }} as loyalty_tier_ly_same_code,
        {{ loyalty_tier_code('csu.lw_loyalty_tier', 'mw') }} as lw_loyalty_tier_code,
        iff(r.order_id is null, 'No Reward', 'Reward') as reward_flag,
        iff(c.c_employeeflag = 'Y'
            and date(c.c_employeestartdate) <= date(t.transactiondate)
            and (c.c_employeeenddate is null or date(c.c_employeeenddate) >= date(t.transactiondate)), 1, 0) as employee_status_at_transaction,
        iff(c.buyeridentification = 'Identified', 1, 0) as buyer_flag,
        to_number(to_char(c.loyalty_signup_date, 'YYYYMMDD')) as loyaltysignupdate,
        -- NOTE legacy difference: presence flag aggregated directly instead of grouping by raw C_LOYALTYFLAG (see JC).
        max(iff(t.c_loyaltyflag is null, 0, 1)) as has_loyalty_flag,
        iff(c.email = 'Unknown', 'N', 'Y') as email_capture_flag,
        case c.loyalty_signup_channel_code when 'ECOMM' then 1 when 'POS' then 2 end as loyalty_signup_channel,
        case os.type when 'Digital' then 1 when 'Physical' then 2 end as channel_flag,
        {{ legacy_hash_key(["'MW'", 't.c_statustype']) }} as hashkey_statustype_mw,
        {{ legacy_hash_key(['pay.payment_methods'], trailing='') }} as hash_key_payment,
        {{ legacy_hash_key(["coalesce(z.zip, iff(os.type = 'Physical', os.zip, null))"], trailing='') }} as hash_key_geography
    from transactions as t
    inner join promo_allocated_lines as pcd
        on pcd.sourcetransactionitemnumber = t.sourcetransactionitemnumber
       -- NOTE legacy difference: legacy joined on the item number only; transactionid prevents cross-transaction fan-out.
       and pcd.transactionid = t.transactionid
    inner join keys as k
        on k.mastercustomerid = t.mastercustomerid
    left join {{ ref('int_transaction_payments_mw__aggregated_to_transactions') }} as pay
        on pay.transactionid = t.transactionid
    -- NOTE legacy difference: products joined every category (row fan-out); one primary category per product (D14).
    left join {{ ref('int_product_attributes_mw__hashed') }} as p
        on p.source_id = t.productid
    left join order_rewards as r
        on r.order_id = t.transactionid
    left join customers as c
        on c.mastercustomerid = t.mastercustomerid
    left join {{ ref('stg_cdp_mw__organizationsummary') }} as os
        on os.id = t.organizationid
    left join {{ ref('fct_transaction_loyalty_tier__mw') }} as csu
        on csu.mastercustomer_id = t.mastercustomerid
       and csu.date_key = t.transaction_date_key
       and csu.mastercustomer_transaction_sequence = t.mastercustomertransactionsequence
    left join {{ ref('stg_cdp_mw__address') }} as a2
        on a2.sourceaddressnumber = t.c_billingaddress
    left join zip_dma as z
        on z.zip = iff(a2.country = 'US', a2.zip, null)
    group by all

),

transaction_rows as (

    select
        '1_transaction' as row_type,
        l.transaction_id as load_key,
        null::varchar as sourcetransactionitemnumber,
        -- Legacy match: Promo Id comes straight from the promo dimension, so it is NULL when the message has no match
        -- (the customer-only rows below use 0, as in the procedure).
        dp.id as promo_id,
        l.promo_code,
        l.loyalty_key,
        l.transaction_date,
        l.organization_id,
        l.product_id,
        l.transaction_id,
        l.price_type,
        l.master_customer_key,
        l.sale_revenue,
        l.other_revenue,
        l.discount,
        l.other_cost,
        l.shipping_cost,
        l.quantity,
        l.cost_basis,
        l.loyalty_points_redeemed,
        l.loyalty_points_earned,
        l.shipping_revenue,
        l.promo_sale_revenue,
        l.promo_other_revenue,
        l.promo_discount,
        l.promo_other_cost,
        l.promo_shipping_cost,
        l.promo_quantity,
        l.promo_cost_basis,
        l.promo_loyalty_points_redeemed,
        l.promo_loyalty_points_earned,
        l.hash_key_status_type,
        l.hash_key_loyalty,
        l.hash_key_transaction_attributes,
        ifnull(ga.id, 0) as channel_key,
        {{ legacy_hash_key(['l.loyalty_tier_week_code', 'l.loyalty_tier_month_code', 'l.loyalty_tier_quarter_code', 'l.loyalty_tier_year_code', 'l.loyalty_tier_ly_same_code', 'l.lw_loyalty_tier_code']) }} as hash_key_loyalty_tier,
        l.reward_flag,
        l.employee_status_at_transaction,
        l.buyer_flag,
        l.loyaltysignupdate,
        m.min_loyalty_signup_date,
        m.max_loyalty_signup_date,
        max(l.has_loyalty_flag) over (partition by l.transaction_id) as c_loyaltyflag,
        l.email_capture_flag,
        l.loyalty_signup_channel,
        l.channel_flag,
        l.hashkey_statustype_mw,
        l.hash_key_payment,
        l.hash_key_geography
    from lines as l
    left join {{ ref('dim_ga_channel') }} as ga
        on ga.source = l.mkt_source
       and ga.channel = l.mkt_channel
       and ga.channel_type = l.mkt_channel_type
       and ga.channel_sub_type = l.mkt_channel_sub_type
       and ga.initiative = l.mkt_initiative
       and ga.source_initiative = l.mkt_source_initiative
       and ga.c_campaign = l.mkt_campaign
    left join {{ ref('dim_promo') }} as dp
        on dp.messageid = l.promo_code
    left join signup_range as m
        on m.master_customer_key = l.master_customer_key

),

customer_only_rows as (

    -- Loyalty members who signed up in the fact window (bot-filtered sign-up date) and have no fact-window transactions.
    select
        '2_customer_only' as row_type,
        '__customer_only__' as load_key,
        null::varchar as sourcetransactionitemnumber,
        0 as promo_id,
        null::varchar as promo_code,
        null::varchar as loyalty_key,
        null::number as transaction_date,
        null::varchar as organization_id,
        null::number as product_id,
        null::varchar as transaction_id,
        null::varchar as price_type,
        k.customer_id as master_customer_key,
        null::number as sale_revenue,
        null::number as other_revenue,
        null::number as discount,
        null::number as other_cost,
        null::number as shipping_cost,
        null::number as quantity,
        null::number as cost_basis,
        null::number as loyalty_points_redeemed,
        null::number as loyalty_points_earned,
        null::number as shipping_revenue,
        null::number as promo_sale_revenue,
        null::number as promo_other_revenue,
        null::number as promo_discount,
        null::number as promo_other_cost,
        null::number as promo_shipping_cost,
        null::number as promo_quantity,
        null::number as promo_cost_basis,
        null::number as promo_loyalty_points_redeemed,
        null::number as promo_loyalty_points_earned,
        null::number as hash_key_status_type,
        null::number as hash_key_loyalty,
        null::number as hash_key_transaction_attributes,
        0 as channel_key,
        null::number as hash_key_loyalty_tier,
        null::varchar as reward_flag,
        null::number as employee_status_at_transaction,
        0 as buyer_flag,
        to_number(to_char(c.loyalty_signup_date, 'YYYYMMDD')) as loyaltysignupdate,
        null::number as min_loyalty_signup_date,
        null::number as max_loyalty_signup_date,
        null::number as c_loyaltyflag,
        iff(c.email = 'Unknown', 'N', 'Y') as email_capture_flag,
        case c.loyalty_signup_channel_code when 'ECOMM' then 1 when 'POS' then 2 end as loyalty_signup_channel,
        null::number as channel_flag,
        null::number as hashkey_statustype_mw,
        {{ legacy_hash_key(['null'], trailing='') }} as hash_key_payment,
        {{ legacy_hash_key(['null'], trailing='') }} as hash_key_geography
    from customers as c
    inner join keys as k
        on k.mastercustomerid = c.mastercustomerid
    inner join calendar as tl
        on tl.date = date(c.loyalty_signup_date)
       and tl.fiscal_year >= {{ var('marketing_fact_start_fiscal_year') }}
    where not exists (
        select 1
        from {{ ref('stg_cdp_mw__transactionsummary') }} as ts
        inner join calendar as cal
            on cal.date = date(ts.transactiontimestamp)
        where cal.fiscal_year >= {{ var('marketing_fact_start_fiscal_year') }}
          and ts.mastercustomerid = c.mastercustomerid
    )

),

unioned as (

    select * from transaction_rows
    union all
    select * from customer_only_rows

)

select
    {{ dbt_utils.generate_surrogate_key(['row_type', 'transaction_id', 'product_id', 'promo_code', 'price_type', 'hash_key_transaction_attributes', 'master_customer_key']) }} as transaction_line_key,
    *
from unioned
