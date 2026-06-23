{% macro pct_above_limit(column_name, threshold) %}

ROUND(
    100.0 * SUM(
        CASE
            WHEN {{ column_name }} > {{ threshold }}
            THEN 1
            ELSE 0
        END
    ) / NULLIF(COUNT(*), 0),
    2
)

{% endmacro %}