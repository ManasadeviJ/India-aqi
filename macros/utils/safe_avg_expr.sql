{% macro safe_avg_expr(column_name) %}

AVG(
    CASE
        WHEN {{ column_name }} IS NULL THEN NULL
        WHEN {{ column_name }} < 0 THEN NULL
        ELSE {{ column_name }}
    END
)

{% endmacro %}