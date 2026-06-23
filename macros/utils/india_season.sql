{% macro india_season(month_col) %}

CASE

    WHEN {{ month_col }} IN (10,11,12,1)
        THEN 'Winter'

    WHEN {{ month_col }} IN (2,3,4,5)
        THEN 'Summer'

    WHEN {{ month_col }} IN (6,7,8,9)
        THEN 'Monsoon'

    ELSE 'Unknown'

END

{% endmacro %}