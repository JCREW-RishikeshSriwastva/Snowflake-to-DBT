{% macro html_entity_decode(input) %}
    {% set decoded = input %}
    {% set decoded = replace(decoded, '\'&reg;\'','\'®\'') %}
    {% set decoded = replace(decoded, '\'&copy;\'','\'©\'') %}
    {% set decoded = replace(decoded, '\'&eacute;\'','\'é\'') %}
    {% set decoded = replace(decoded, '\'&quot;\'','\'"\'') %}
    {% set decoded = replace(decoded, '\'&apos;\'','\'\\\'\'') %}
    {% set decoded = replace(decoded, '\'&amp;\'','\'&\'') %}
    {% set decoded = replace(decoded, '\'&trade;\'','\'™\'') %}
    {% set decoded = replace(decoded, '\'&iacute;\'','\'í\'') %}
    {% set decoded = replace(decoded, '\'&ccedil;\'','\'ç\'') %}
    {% set decoded = replace(decoded, '\'&Ccedil;\'','\'Ç\'') %}
    {% set decoded = replace(decoded, '\'&ouml;\'','\'ö\'') %}
    {% set decoded = replace(decoded, '\'&Eacute;\'','\'É\'') %}
    {% set decoded = replace(decoded, '\'&aacute;\'','\'á\'') %}
    {% set decoded = replace(decoded, '\'&ntilde;\'','\'ñ\'') %}
    {% set decoded = replace(decoded, '\'&egrave;\'','\'è\'') %}
    {% set decoded = replace(decoded, '\'&ecirc;\'','\'ê\'') %}
    {% set decoded = replace(decoded, '\'&uacute;\'','\'ú\'') %}
    {% set decoded = replace(decoded, '\'&mdash;\'','\'—\'') %}
    {% set decoded = replace(decoded, '\'&icirc;\'','\'î\'') %}
    {% set decoded = replace(decoded, '\'&deg;\'','\'°\'') %}
    {% set decoded = replace(decoded, '\'&agrave;\'','\'à\'') %}
    {% set decoded = replace(decoded, '\'&oelig;\'','\'œ\'') %}
    {{ decoded }}
{% endmacro %}