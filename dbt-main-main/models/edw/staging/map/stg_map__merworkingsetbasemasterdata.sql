WITH source AS (

    SELECT * FROM {{ source('map', 'merworkingsetbasemasterdata') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['periodid', 'workingsetid']) }} AS pk,
        periodid as period_id,
        workingsetid as working_set_id,
        classid as class_id,
        subclassid as subclass_id,
        directrolloutid as direct_rollout_id,
        retailrolloutid as retail_rollout_id,
        seasonid as season_id

    FROM source

)

SELECT * FROM renamed
