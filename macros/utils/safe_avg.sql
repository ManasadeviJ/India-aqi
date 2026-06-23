{% macro safe_avg(column_name) %}

AVG(
    CASE
        WHEN {{ column_name }} IS NULL THEN NULL
        WHEN {{ column_name }} < 0 THEN NULL
        ELSE {{ column_name }}
    END
)

{% endmacro %}

-- {% macro safe_avg(column_name) %}

-- AVG(
--     CASE
--         WHEN {{ column_name }} IS NULL THEN NULL
--         WHEN {{ column_name }} < 0 THEN NULL
--         WHEN '{{ column_name }}' = 'rspm'
--              AND {{ column_name }} > 600
--         THEN NULL
--         ELSE {{ column_name }}
--     END
-- )

-- {% endmacro %}