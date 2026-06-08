
  
    
        create or replace table `india_aqi`.`gold_gold`.`goal1_city_aqi_monthly`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- goal1_city_aqi_monthly.sql
-- Goal 1: Monthly AQI per city.
-- Answers: Which month is always worst? How does Delhi's AQI move month by month?
-- Uses rolling average and same-month-last-year comparison.



WITH monthly AS (

    SELECT
        year,
        month,
        DATE_TRUNC('month', pollution_date)::DATE     AS month_start_date,
        season,
        city,
        state,
        india_region,
        is_stubble_burning_season,
        monitoring_era,
        data_source,

        ROUND(AVG(avg_rspm),    2)                      AS avg_rspm,
        ROUND(AVG(avg_pm2_5),   2)                      AS avg_pm2_5,
        ROUND(AVG(avg_no2),     2)                      AS avg_no2,
        ROUND(AVG(aqi_derived), 2)                      AS avg_aqi,
        ROUND(MAX(aqi_derived), 2)                      AS max_aqi,

        
    ROUND(
        100.0 * SUM(CASE WHEN avg_pm2_5 > 60 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_pm2_5), 0),
    2)
          AS pct_days_unhealthy_pm25,
        
    ROUND(
        100.0 * SUM(CASE WHEN avg_rspm > 100 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_rspm), 0),
    2)
          AS pct_days_unhealthy_rspm,

        COUNT(*)                                        AS days_with_data

    FROM `india_aqi`.`gold_gold`.`fct_pollution_daily`
    WHERE city IS NOT NULL
      AND data_source = 'archive_1987_2015'
    GROUP BY
        year, month, month_start_date, season, city,
        state, india_region, is_stubble_burning_season,
        monitoring_era, data_source

),

with_rolling AS (

    SELECT
        *,

        -- 3-month rolling average to smooth noise
        ROUND(AVG(avg_rspm) OVER (
            PARTITION BY city
            ORDER BY month_start_date
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ), 2)                                           AS rspm_3mo_rolling,

        ROUND(AVG(avg_pm2_5) OVER (
            PARTITION BY city
            ORDER BY month_start_date
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ), 2)                                           AS pm25_3mo_rolling,

        -- Same month last year — seasonal comparison
        LAG(avg_aqi, 12) OVER (
            PARTITION BY city ORDER BY month_start_date
        )                                               AS same_month_last_year_aqi

    FROM monthly

)

SELECT
    *,
    
    ROUND(
        100.0 * (avg_aqi - same_month_last_year_aqi)
        / NULLIF(same_month_last_year_aqi, 0),
    2)
 AS aqi_yoy_same_month_pct
FROM with_rolling
ORDER BY city, month_start_date
  