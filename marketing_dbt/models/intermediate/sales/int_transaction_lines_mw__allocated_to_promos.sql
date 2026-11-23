-- Transaction line measures split evenly across the promo messages on the line (CTE promo_code in Adhoc_Transaction_MW.sql).
-- Grain: one row per transaction item x promo message (one row with messageid NULL when the line has no promo).
-- NOTE legacy difference: legacy MW allocated promos from FY2023 while the fact kept FY2024+; both now use
-- var('marketing_fact_start_fiscal_year') (design D34). Rows before the fact window were never reported.
with transactions as (

    select t.*
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t
    inner join {{ ref('int_calendar__enriched') }} as c
        on c.date = to_date(t.transactiontimestamp)
    where c.fiscal_year >= {{ var('marketing_fact_start_fiscal_year') }}

),

messages as (

    select * from {{ ref('stg_cdp_mw__transactionitemmessagexref') }}

),

lines as (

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
    from transactions as t
    left join messages as m
        on m.sourcetransactionitemnumber = t.sourcetransactionitemnumber

)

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
    -- NOTE legacy difference: the procedure divided the wrong column for the next five measures when a promo
    -- message existed (copy-paste: OTHERREVENUE <- QUANTITY, DISCOUNT <- COSTBASIS, LOYALTYPOINTSREDEEMED and
    -- LOYALTYPOINTSEARNED <- SHIPPINGCOST, SHIPPINGREVENUE <- OTHERCOST). Each measure is now divided by its own
    -- column (design D31), so per-transaction sums reconcile to the CDP line totals.
    iff(messageid is not null, otherrevenue / promo_message_count, otherrevenue) as p_otherrevenue,
    iff(messageid is not null, discount / promo_message_count, discount) as p_discount,
    iff(messageid is not null, c_loyaltypointsredeemed / promo_message_count, c_loyaltypointsredeemed) as pc_loyaltypointsredeemed,
    iff(messageid is not null, c_loyaltypointsearned / promo_message_count, c_loyaltypointsearned) as pc_loyaltypointsearned,
    iff(messageid is not null, shippingrevenue / promo_message_count, shippingrevenue) as p_shippingrevenue
from lines
