-- goal1_state_aqi_annual.sql
-- Goal 1: Annual pollution per state with year-over-year change.
-- Answers: Did India's air get cleaner? Which states improved? Which worsened?

{{ config(materialized='table', file_format='delta') }}

WITH base AS (

    SELECT
        year,
        state,
        india_region,
        data_source,

        ROUND(AVG(avg_so2),    2)                       AS avg_so2,
        ROUND(AVG(avg_no2),    2)                       AS avg_no2,
        ROUND(AVG(avg_rspm),   2)                       AS avg_rspm,
        ROUND(AVG(avg_pm2_5),  2)                       AS avg_pm2_5,
        ROUND(AVG(aqi_derived),2)                       AS avg_aqi,

        {{ pct_above_limit('avg_rspm',  100) }}         AS pct_days_rspm_above_cpcb,
        {{ pct_above_limit('avg_rspm',   45) }}         AS pct_days_rspm_above_who,
        {{ pct_above_limit('avg_pm2_5',  60) }}         AS pct_days_pm25_above_cpcb,
        {{ pct_above_limit('avg_pm2_5',  15) }}         AS pct_days_pm25_above_who,
        {{ pct_above_limit('avg_no2',    80) }}         AS pct_days_no2_above_cpcb,

        COUNT(DISTINCT city)                            AS cities_monitored,
        COUNT(*)                                        AS total_records

    FROM {{ ref('fct_pollution_daily') }}
    WHERE state IS NOT NULL
      AND data_source = 'archive_1987_2015'
    GROUP BY year, state, india_region, data_source

),

with_yoy AS (

    SELECT
        curr.*,

        {{ yoy_change('curr.avg_rspm',  'prev.avg_rspm')  }} AS rspm_yoy_pct,
        {{ yoy_change('curr.avg_no2',   'prev.avg_no2')   }} AS no2_yoy_pct,
        {{ yoy_change('curr.avg_so2',   'prev.avg_so2')   }} AS so2_yoy_pct,
        {{ yoy_change('curr.avg_pm2_5', 'prev.avg_pm2_5') }} AS pm25_yoy_pct,
        {{ yoy_change('curr.avg_aqi',   'prev.avg_aqi')   }} AS aqi_yoy_pct,

        CASE
            WHEN {{ yoy_change('curr.avg_aqi', 'prev.avg_aqi') }} < -5 THEN 'Improving'
            WHEN {{ yoy_change('curr.avg_aqi', 'prev.avg_aqi') }} >  5 THEN 'Worsening'
            ELSE 'Stable'
        END                                                  AS trend_direction

    FROM base curr
    LEFT JOIN base prev
           ON curr.state = prev.state
          AND curr.year  = prev.year + 1

)

SELECT * FROM with_yoy
ORDER BY year, state
