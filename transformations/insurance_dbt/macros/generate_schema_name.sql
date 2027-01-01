{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.dataset }}
    {%- else -%}
        insurance_{{ custom_schema_name }}
    {%- endif -%}
{%- endmacro %}
