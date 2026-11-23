with first_purchase as(
select  -- Direct Orders (non-return)
    td.Transaction_ID,
    pm.Partner_ID,
    td.Transaction_Date as Transaction_Date,
    td.Channel, 
    td.Order_Brand, 
    td.Store_no, 
    pm.Card_Type, 
    cast(sum(ma.Subtotal) as decimal(10,2)) as Subtotal,
    cast(ma.subtotal*(DIV0(pm.Order_Total,td.ztot)) as decimal(10,2)) as SUBTOTAL_SYF,
    '20%' as "JCCC FIRST DAY DISCOUNT",
    cast((0.2*SUBTOTAL_SYF) as decimal(10,2)) as Discount_Value,
    cast((0.05*SUBTOTAL_SYF) as decimal(10,2)) as SYF_Funded,
    (cast(pm.Order_Total as decimal(10,2))) as Order_Total
from( 
		(select mol.order_id, sum(mol.unit_price) as Subtotal 
        from MAO.MAO_DEFAULT_ORDER.ORD_ORDER_LINE mol 
        where mol._fivetran_deleted='FALSE' 
        and mol.min_fulfillment_status_id 
        not in ('9000','18000','13000','15000','19000','8000') -- Excluded all status of cancellation and return. removed 8500 to keep returned original order
        group by mol.order_id) MA -- Joining with MAO base table "order line" to fetch the required subtotal price(not available in t_demand) 
	join 
		(select
		d.zbm_po as Transaction_ID,
		d.zcalday as Transaction_Date,
		d.zorh_id as ZORH_ID,
        d.ztot_amt as ztot,
		'ECOMM' as Channel,
		upper(d.zordbd) as Order_Brand,
		case when d.zdem_str is not null then d.zdem_str else 'NA' end as Store_No
		from edw.analytics.t_demand D -- to Fetch direct orders' KPI
		where 1=1
		and (ZPRM_CD like '%JCCWELCOME%' or ZPRM_CD like 'JMC%')
		and d.ztype_cd in ('ORD')
		and d.zstat_cd in ('V','R')
		and d.calday >= '20260830'
        and d.calday<='20261003'
		group by all) TD
	on TD.Transaction_ID = MA.order_id
	join
		(select 
		p.zorh_id as ZORH_ID,
        p.zwall_id as Partner_ID,
        p.zccdbrand as Card_Type,
        sum(p.amount) as Order_Total     
		from edw.analytics.t_payment_all P -- to Fetch direct orders' payment type and card used
		where p.zccdbrand in ('JCCC','TSJCCC','JCCB','TSJCCB')
		and p.ZSTATE_CD = 'BIL' group by all) PM
	on TD.ZORH_ID = PM.ZORH_ID)
		group by all
    
UNION 

select --Direct Orders (return)
    td_ret.Transaction_ID,
    pm_ret.Partner_ID,
    td_ret.Transaction_Date as Transaction_Date,
    td_ret.Channel, 
    td_ret.Order_Brand, 
    td_ret.Store_no, 
    pm_ret.Card_Type, 
    cast(sum(ma_ret.Subtotal) as decimal(10,2)) as Subtotal,
    case when Subtotal < 0 then -1*(cast(ma_ret.subtotal*(DIV0(pm_ret.Order_Total,td_ret.ztot)) as decimal(10,2)))
         else (cast(ma_ret.subtotal*(DIV0(pm_ret.Order_Total,td_ret.ztot)) as decimal(10,2)))
         end as SUBTOTAL_SYF,
    '20%' as "JCCC FIRST DAY DISCOUNT",
    cast((0.2*SUBTOTAL_SYF) as decimal(10,2)) as Discount_Value,
    cast((0.05*SUBTOTAL_SYF) as decimal(10,2)) as SYF_Funded,
    case when Subtotal < 0 then -1*(cast(pm_ret.Order_Total as decimal(10,2)))
         else cast(pm_ret.Order_Total as decimal(10,2))
         end as Order_Total
from(
		(select mol.order_id, sum(mol.unit_price) as Subtotal from MAO.MAO_DEFAULT_ORDER.ORD_ORDER_LINE mol where       
		mol._fivetran_deleted='FALSE' and mol.min_fulfillment_status_id in ('8500','18000','8000','11000','13000','15000') group by mol.order_id)MA_RET
    join
		(select
		d.zbm_po as Transaction_ID,
		d.zorh_id as ZRORH_ID,
		d.zcalday as Transaction_Date,
        d.ztot_amt as ztot,
		'ECOMM' as Channel,
		upper(d.zordbd) as Order_Brand,
		case when d.zdem_str is not null then d.zdem_str else 'NA' end as Store_No,
		d.ztot_amt as Order_Total
		from edw.analytics.t_demand D
		where 1=1
		and ZTYPE_CD = 'RET'
		and ZRORH_ID in 
        (select ZORH_ID from t_demand where (ZPRM_CD like '%JCCWELCOME%' or ZPRM_CD like 'JMC%') and d.calday >= '20260830'
        and d.calday<='20261003')
		and d.calday >= '20260830'
        and d.calday<='20261003'
		group by all) TD_RET
    on TD_RET.Transaction_ID = MA_RET.order_id
    join 
		(select
		p.zorh_id as ZORH_ID,
        p.zwall_id as Partner_ID,
		p.zccdbrand as Card_Type,
		sum(p.amount) as Order_Total 
		from edw.analytics.t_payment_all P
		where 1=1
		and p.ZSTATE_CD = 'CRD'
		and p.zccdbrand in ('JCCC','TSJCCC','JCCB','TSJCCB')
		group by all) pm_ret
    on td_ret.zrorh_id = pm_ret.zorh_id
    ) group by all
      
UNION
    select
      Totals.Transaction_ID as Transaction_ID,
      get_pos_partnerid.partner_id as Partner_ID,
      Totals.calday as Transaction_Date,
      'RETAIL' as Channel,
      case   when Totals.distr_chan = 'F4' then 'FACTORY'
             when Totals.distr_chan = 'R3' then 'JCREW'
             when Totals.distr_chan = 'R6' then 'MADEWELL'
     end as Order_Brand,
     Totals.plant as Store_No,
     Totals.rt_paymeth as Card_Type,
     cast(Totals.TotalOrder as decimal(10,2)) as Subtotal,
     cast(Subtotal*(DIV0(FinalAmt,Totals_t.FinalAmt_total)) as decimal(10,2)) as SUBTOTAL_SYF,
     '20%' as "JCCC FIRST DAY DISCOUNT",
     cast((0.2*SUBTOTAL_SYF) as decimal(10,2)) as Discount_Value,
     cast((0.05*SUBTOTAL_SYF) as decimal(10,2)) as SYF_Funded,
     cast(FinalAmt as decimal(10,2)) as Order_Total
   from -- using subquery and self join to eliminate the zeroes issue in subtotal as Promo values are defined on different orderline within an order
      ( select distinct
              concat((case when SP."DISTR_CHAN" in ('R3','F4') then '001'
                        else '002' end),
            lpad(SP."PLANT", 5 ,'0'),
            SP."CALDAY",
            RIGHT(SP."RT_POSNO", 5) ,
            '000000000',
            right(SP."RT_RECNUMB", 6))
        as Transaction_ID
           from edw.analytics.t_sales_payment sp
              where sp.ZBBYCPNUM in ('099107593896','099107594044','099107565976','099103888653','099103888621')
                  ) Qualified
      JOIN
      ( select 
              concat((case when SP."DISTR_CHAN" in ('R3','F4') then '001'
                        else '002' end),
            lpad(SP."PLANT", 5 ,'0'),
            SP."CALDAY",
            RIGHT(SP."RT_POSNO", 5) ,
            '000000000',
            right(SP."RT_RECNUMB", 6))
        as Transaction_ID,
        calday,
              sum(rt_salspet) TotalOrder,
              sum(rt_meanpay) FinalAmt,
              distr_chan,
              plant,
              rt_paymeth
           from
              edw.analytics.t_sales_payment sp
              where 1=1
              and sp.rt_paymeth in ('JCRW','CB')
              and calday >= '20260830'
              and calday<='20261003'
           group by all ) Totals
         on Qualified.Transaction_ID = Totals.Transaction_ID
     JOIN
     ( select
            concat((case when SP."DISTR_CHAN" in ('R3','F4') then '001'
                        else '002' end),
            lpad(SP."PLANT", 5 ,'0'),
            SP."CALDAY",
            RIGHT(SP."RT_POSNO", 5) ,
            '000000000',
            right(SP."RT_RECNUMB", 6))
        as Transaction_ID,
              sum(rt_meanpay) FinalAmt_total,
           from
              edw.analytics.t_sales_payment sp
              where 1=1
              and calday >= '20260830'
              and calday<='20261003'
           group by all ) Totals_t
        on Totals.Transaction_ID = Totals_t.Transaction_ID
      LEFT JOIN 
        (select (lpad(organization_id,3,'0') || 
                lpad(rtl_loc_id,5,'0') ||
                to_char(to_date(left(business_date,10),'yyyy-mm-dd'),'YYYYMMDD') 
                || lpad(wkstn_id,5,'0') || 
                lpad(trans_seq,15,'0'))  as POS_TRANSACTIONID,
         string_value as partner_id
         from pospdb.posp_dtv.trl_rtrans_lineitm_p
         where property_code in ('JCG_PARTNER_ID_PLCC','JCG_PARTNER_ID_COBRAND')
         ) get_pos_partnerid
         on Totals.Transaction_ID = get_pos_partnerid.POS_TRANSACTIONID
         where calday is not null
         and Order_Total <> 0
         and Subtotal <> 0
         group by all
),

-- CTE to fetch those transactions where signup to jccc or cb was before 04/28/2025 (launch date of JCCC)
old_signups as(
select cs.mastercustomerid as mastercustomerid,ts.transactionid as transactionid,c_plccsignupdate, c_cobrandsignupdate,
     case when ifnull(c_plccsignupdate,'01/01/1980')>c_cobrandsignupdate 
         then c_plccsignupdate 
         when ifnull(c_plccsignupdate,'01/01/1980')<c_cobrandsignupdate 
         then c_cobrandsignupdate 
         when ifnull(c_cobrandsignupdate,'01/01/1980')>c_plccsignupdate 
         then c_cobrandsignupdate
         when ifnull(c_cobrandsignupdate,'01/01/1980')<c_plccsignupdate 
         then c_plccsignupdate else null
end as signup_date
from cdp_jc.public.transactionsummary ts
join cdp_jc.public.customersummary cs
on ts.mastercustomerid = cs.mastercustomerid
where 1=1
and ts.transactionid in(select distinct transaction_id from first_purchase)
and (signup_date is null OR to_char(signup_date,'YYYYMMDD') < '20240428')
),

--eliminating the transactions with old signups identified in previous CTE to create a refined list
refined_list as(
select * from first_purchase where transaction_id not in (select transactionid from old_signups)
),

--Adding the syf provided columns to our resultset with roundoff
final as(
select *,
DIV0NULL(SYF_Funded, Order_total)*100 as SYF_Funded_perc_of_Order_Total_init,
cast(DIV0NULL(SUBTOTAL_SYF, SUBTOTAL)*100 as decimal(10,2)) as SUBTOTAL_SYF_perc_of_Subtotal_init,
cast(DIV0NULL(ORDER_TOTAL, SUBTOTAL_SYF)*100 as decimal(10,2)) as Order_Total_perc_of_SUBTOTAL_SYF_init,
cast((Order_Total_perc_of_SUBTOTAL_SYF_init*DISCOUNT_VALUE*0.25)/100 as decimal(10,2)) as Estimated_SYF_Portion_of_Discount,
from refined_list
)

-- Refining the columns with concat and adding the additional boolean column from syf
select *
EXCLUDE(SYF_Funded_perc_of_Order_Total_init,SUBTOTAL_SYF_perc_of_Subtotal_init,Order_Total_perc_of_SUBTOTAL_SYF_init,Estimated_SYF_Portion_of_Discount)
,
concat((cast(SYF_Funded_perc_of_Order_Total_init as decimal(10,2))),'%') as SYF_Funded_perc_of_Order_Total,
concat(SUBTOTAL_SYF_perc_of_Subtotal_init,'%') as SUBTOTAL_SYF_perc_of_Subtotal,
concat(Order_Total_perc_of_SUBTOTAL_SYF_init,'%') as Order_Total_perc_of_SUBTOTAL_SYF,
Estimated_SYF_Portion_of_Discount,
CASE WHEN ABS(DIV0NULL(Estimated_SYF_Portion_of_Discount, SYF_FUNDED) - 1) < 0.1 THEN 'TRUE'
        ELSE 'FALSE'
        END as Estimate_SYF_Funded_Match
from final;