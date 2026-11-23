


-- mao item master stage data
-- no filtering (including fivetran_deletes)
-- all fields for now, created additional fields based on this table only
-- did not do any renames or recasting or NULL removals

-- will we need to snapshot this, if we need the cost to have effective dates
-- do we even use this cost vs MBEW for these orders?   How does SAP determine demand cost?

with

source as (

    SELECT * FROM {{ source('src_default_item__mao', 'itm_item') }}
),

renamed as (

    select 

        -- taking all columns for now, until we confirm what we truly need
        
        pk as item_pk,
        item_id,
        style,
        ext_primary_upc as upc_code,
        ext_itemcost as item_cost,

        created_timestamp as created_at_utc,
        updated_timestamp as updated_at_utc,

        _fivetran_synced as _fivetran_synced_utc,
        _fivetran_deleted,


        -- add more fields

        -- est fields for reporting purposes

        convert_timezone('America/New_York',created_timestamp) as created_at,
        convert_timezone('America/New_York',updated_timestamp) as updated_at,
        convert_timezone('America/New_York',_fivetran_synced) as _fivetran_synced,


        -- set a good non merch ind (as one on order_line field does not seem to be valid)
        
        case 
            when left(style,5) IN ('99999','00999','99101') 
                 and try_to_number(item_id) is not null             -- only non merch are numeric item ids
            then true    
            when upc_code in ('555001','555002')                    -- dont see any 555001 or 555002 in the mao item master
            then true
            else false
        end as is_non_merch


    from  source


)

select * from renamed
  