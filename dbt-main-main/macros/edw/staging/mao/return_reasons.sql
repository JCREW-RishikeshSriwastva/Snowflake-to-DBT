{% macro return_reasons() %}

{% set return_reasons = [
    'REX',
    'NOF',
    'DEF',
    'INF',
    'DAMAGED',
    'IOT',
    'IWO',
    'OTHER',
    'IDP',
    'NWP',
    'IDF',
    'IWD',
    'NRP',
    'CNE',
    'SGC',
    'ITEM DOES NOT FIT',
    'SHIPMENT NOT RECEIVED - UPS',
    'NULL',
    'CHM',
    'WIS',
    'IWR',
    'MRS',
    'TOL',
    'ATL',
    'ICD',
    'NSC',
    'SHIPMENT NOT RECEIVED - USPS',
    'RETURN NOT RECEIVED',
    'ITEM MISSING',
    'OVR',
    'WRONG ITEM RECEIVED/MIXED ORDER',
    'RNR',
    'ITM',
    'FNE',
    'WRM',
    'SRU',
    'TOS',
    'COLOR MISMATCH',
    'QNE',
    'IDM',
    'SRS',
    'OTR',
    'DIR',
    'INP'
] %}


{{ return (return_reasons) }}

{% endmacro %}
