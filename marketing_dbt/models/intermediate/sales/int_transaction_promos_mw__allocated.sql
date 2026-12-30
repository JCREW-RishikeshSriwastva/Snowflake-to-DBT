{{ config(materialized='table', tags=['mw']) }}

with promo_transactions as (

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

)

select * from promo_allocated_lines
