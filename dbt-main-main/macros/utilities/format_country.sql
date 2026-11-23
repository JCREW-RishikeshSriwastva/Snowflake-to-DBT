{# /*
    format_country() accepts a column name 'country' and returns a formatted version
    default: col vlaue with '&' replaced with 'and'
*/ #}
{% macro format_country(col) %}
    case
        when {{ col }} is null                             then ''
        when lower({{ col }})='(not set)'                  then ''
        when {{ col }}='Côte d’Ivoire'                     then 'Cote D Ivoire'
        when {{ col }}='Curaçao'                           then 'Curacao'
        when {{ col }}='Réunion'                           then 'Reunion'
        when {{ col }}='Myanmar (Burma)'                   then 'Myanmar'
        when {{ col }}='Türkiye'                           then 'Turkey'
        when {{ col }}='St. Barthélemy'                    then 'Saint Barthelemy'
        when {{ col }}='St. Kitts & Nevis'                 then 'Saint Kitts and Nevis'
        when {{ col }}='St. Lucia'                         then 'Saint Lucia'
        when {{ col }}='St. Martin'                        then 'Saint Martin'
        when {{ col }}='St. Vincent & Grenadines'          then 'Saint Vincent and The Grenadines'
        when {{ col }}='Åland Islands'                     then 'Aland Islands'
        when {{ col }}='Brunei'                            then 'Brunei Darussalam'
        when {{ col }}='Congo - Brazzaville'               then 'Congo'
        when {{ col }}='Czechia'                           then 'Czech Republic'
        when {{ col }}='Falkland Islands (Islas Malvinas)' then 'Falkland Islands (Malvinas)'
        when {{ col }}='Hong Kong'                         then 'Hong Kong Sar of China'
        when {{ col }}='Iran'                              then 'Iran (Islamic Republic of)'
        when {{ col }}='Laos'                              then 'Lao Peoples Democratic Republic'
        when {{ col }}='Libya'                             then 'Libyan Arab Jamahiriya'
        when {{ col }}='Macao'                             then 'Macau Sar of China'
        when {{ col }}='Palestine'                         then 'Palestinian Territories'
        when {{ col }}='Russia'                            then 'Russian Federation'
        when {{ col }}='São Tomé & Príncipe'               then 'Sao Tome and Principe'
        when {{ col }}='Slovakia'                          then 'Slovakia (Slovak Republic)'
        when {{ col }}='Syria'                             then 'Syrian Arab Republic'
        when {{ col }}='Taiwan'                            then 'Taiwan Region'
        when {{ col }}='U.S. Virgin Islands'               then 'US Virgin Islands'
        when {{ col }}='Vietnam'                           then 'Viet Nam'
        when {{ col }}='Svalbard & Jan Mayen'              then 'Svalbard and Jan Mayen Islands'
        when {{ col }}='Wallis & Futuna'                   then 'Wallis and Futuna Islands'
        when {{ col }}='North Macedonia'                   then 'Macedonia'
        else replace ({{ col }},'&', 'and')
     end
{% endmacro %}
