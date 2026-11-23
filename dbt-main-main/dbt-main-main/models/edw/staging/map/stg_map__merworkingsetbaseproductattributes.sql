WITH source AS (

    SELECT * FROM {{ source('map', 'merworkingsetbaseproductattributes') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['periodid', 'workingsetid']) }} AS pk,
        periodid as period_id,
        workingsetid as working_set_id,
        customattribute1id as custom_attribute1_id,
        pricepointid as price_point_id,
        customattribute2id as custom_attribute2_id,
        customattribute3id as custom_attribute3_id,
        customattribute4id as custom_attribute4_id,
        shipmodeid as ship_mode_id

    FROM source

)

SELECT * FROM renamed
