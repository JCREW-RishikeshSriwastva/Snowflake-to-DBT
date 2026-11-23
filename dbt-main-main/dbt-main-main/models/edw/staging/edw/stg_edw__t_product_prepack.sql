/*
    Staging for legacy EDW.ANALYTICS.T_PRODUCT_PREPACK.

    Column aliases map BW fields onto the product_prepack mart schema
    for control-report comparison. Only columns that overlap the
    intermediate/mart exposure are staged.

      MATERIAL  → prepack_material_id
      ZBOMCOMP  → component_material_id
      ZCOMP_QT  → component_quantity
      BASE_UOM  → component_base_uom

    Not mapped (no mart counterpart / not comparable):
      ZGENERIC  — generic product id
      ZSTLKN    — BOM item node number (STLKN), not bill_of_material_id (STLNR)
      UPDATE_TS — load timestamp

    Active rows only: exclude DEL_FLAG = 'X'.
*/

SELECT
    COALESCE(TRIM(material), '') AS prepack_material_id,
    COALESCE(TRIM(zbomcomp), '') AS component_material_id,
    ROUND(COALESCE(zcomp_qt, 0), 2) AS component_quantity,
    COALESCE(TRIM(base_uom), '') AS component_base_uom
FROM {{ source('edw', 't_product_prepack') }}
WHERE COALESCE(TRIM(del_flag), '') <> 'X'
