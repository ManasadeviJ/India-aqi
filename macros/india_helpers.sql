{% macro india_season(month_col) %}
    CASE
        WHEN {{ month_col }} IN (10, 11, 12, 1, 2) THEN 'Winter'
        WHEN {{ month_col }} IN (3, 4, 5)           THEN 'Summer'
        WHEN {{ month_col }} IN (6, 7, 8, 9)        THEN 'Monsoon'
        ELSE 'Unknown'
    END
{% endmacro %}

{% macro aqi_category(aqi_col) %}
    CASE
        WHEN {{ aqi_col }} IS NULL  THEN 'Unknown'
        WHEN {{ aqi_col }} <= 50    THEN 'Good'
        WHEN {{ aqi_col }} <= 100   THEN 'Satisfactory'
        WHEN {{ aqi_col }} <= 200   THEN 'Moderate'
        WHEN {{ aqi_col }} <= 300   THEN 'Poor'
        WHEN {{ aqi_col }} <= 400   THEN 'Very Poor'
        ELSE                             'Severe'
    END
{% endmacro %}

{% macro safe_avg(col) %}
    AVG(CASE WHEN {{ col }} > 0 THEN {{ col }} ELSE NULL END)
{% endmacro %}

{% macro pct_above_limit(col, limit) %}
    ROUND(
        100.0 * SUM(CASE WHEN {{ col }} > {{ limit }} THEN 1 ELSE 0 END)
        / NULLIF(COUNT({{ col }}), 0),
    2)
{% endmacro %}

{% macro yoy_change(current_val, prior_val) %}
    ROUND(
        100.0 * ({{ current_val }} - {{ prior_val }})
        / NULLIF({{ prior_val }}, 0),
    2)
{% endmacro %}
