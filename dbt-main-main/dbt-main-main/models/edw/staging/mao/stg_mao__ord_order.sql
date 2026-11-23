
with

source as (

    SELECT * FROM {{ source('src_default_order__mao', 'ord_order') }}

),

renamed as (

    select 

        -- taking just the columns we need so far.  Will revisit as needed

        pk::VARCHAR as order_pk,
        order_id,
        org_id,
        selling_location_id,
        payment_status_id,
        order_type_id,
        is_confirmed,
        is_on_hold,
        is_archive_in_progress,
        min_fulfillment_status_id,
        max_fulfillment_status_id,
        min_return_status_id,
        max_return_status_id,
        return_line_count,
        ext_ordersubtype,
        ext_orderchannel,

        created_timestamp as created_at_utc,
        updated_timestamp as updated_at_utc,
        _fivetran_synced as _fivetran_synced_utc, 

        _fivetran_deleted,


        -- add more fields

        -- est fields for reporting purposes

        convert_timezone('America/New_York',created_timestamp) as created_at,
        convert_timezone('America/New_York',updated_timestamp) as updated_at,
        convert_timezone('America/New_York',_fivetran_synced) as _fivetran_synced,

        date(created_at) AS order_date,
        time(created_at) AS order_time,
        hour(created_at) AS order_hour,


        -- brand/channel

        case
            when org_id like 'JCrewGlobal-US%' then 'J'
            when org_id like 'FactoryGlobal-US%' then 'F'
            when org_id like 'MadewellGlobal-US%' then 'M'
        end as brand_id,
        case
            when brand_id = 'J' then 'JCREW'
            when brand_id = 'F' then 'FACTORY'
            when brand_id = 'M' then 'MADEWELL'
        end as brand,
        case
            when brand_id = 'J' then 'I0'
            when brand_id = 'F' then 'I4'
            when brand_id = 'M' then 'I6'
        end as distribution_channel_id,


        -- archive org_id
        case when org_id like '%ARCH%' 
               or org_id = 'JCREW-US'     -- a few old records have this org_id
             then true 
             else false 
        end as is_archived_org_id,


        -- employee_id
      
        regexp_substr(ext_sfccexplicitpromotioncodes,'\\b\\d{6}\\b',1,1) AS employee_number,


        -- special handling

        case
            when order_type_id = 'Bill No Ship' then 'BLP'
            when order_type_id = 'QCP' then 'SWP'
            when order_type_id = 'Ship No Bill' then 'SNB'
            else 'REG'
        end as special_handling,


        -- Dropship indicator

        case when customer_last_name = 'DROPSHIP' then true else false end as is_dropship,


        -- Payment status desc (lets make a payment status seed)

        case payment_status_id
            when '0.000' then 'Not Applicable'
            when '1000.000' then 'Awaiting Payment Info'
            when '2000.000' then 'Awaiting Authorization'
            when '3000.000' then 'Authorized'
            when '4000.000' then 'Awaiting Settlement'
            when '5000.000' then 'Paid'
            when '6000.000' then 'Awaiting Refund'
            when '7000.000' then 'Refunded'
            else payment_status_id
        end as payment_status,


        -- Order Type ID Group

        case when order_type_id in (
                    'Return', 
                    'Store Return', 
                    'Completed Store Return') 
             then 'Return'
             
             when order_type_id in (
                    'Bill No Ship',
                    'EGC Promo',
                    'EMPLOYEE',
                    'EOP',
                    'QC',
                    'Ship No Bill',
                    'Single Swipe',
                    'US-ECOM',
                    'US-WEB',
                    'eShopWorld')
             then 'Order'
             
             when order_type_id = 'CallCenter Order' 
             then case when min_return_status_id is null 
                       then 'Order' 
                       else 'Return' 
                  end
             
             -- misc order_type_id and/or types not accounted for
             else 'Other'
        
        end as order_type_group,


        -- order subtype
        -- (zordorgn has RTL, STOR, and NULL in the old world, need to confirm why and if needed)

        case
            when ext_ordersubtype in ('MBL','APP') then ext_ordersubtype
            when order_type_id = 'CallCenter Order' then 'CALL'
            when order_type_id = 'Single Swipe' or (order_type_id = 'EMPLOYEE' AND ext_orderchannel = 'POS') then 'SWP'
            when order_type_id = 'NORDSTROM' then 'DROPSHIP'
            else 'WEB'
        end as order_sub_type



    from  source

)

select * from renamed
