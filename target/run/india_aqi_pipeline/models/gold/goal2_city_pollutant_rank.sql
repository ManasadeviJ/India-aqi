
  
    
        create or replace table `india_aqi`.`gold_gold`.`goal2_city_pollutant_rank`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- goal2_city_pollutant_rank.sql
-- Goal 2: Rank every city by pollution per year.
-- Answers: Which city is most polluted? Which improved most year-on-year?



WITH city_annual AS (

    SELECT
        year,
        city,
        state,
        india_region,
        data_source,

        ROUND(AVG(avg_so2),    2)                       AS avg_so2,
        ROUND(AVG(avg_no2),    2)                       AS avg_no2,
        ROUND(AVG(avg_rspm),   2)                       AS avg_rspm,
        ROUND(AVG(avg_pm2_5),  2)                       AS avg_pm2_5,
        ROUND(AVG(avg_pm10),   2)                       AS avg_pm10,
        ROUND(AVG(aqi_derived),2)                       AS avg_aqi,
        ROUND(MAX(aqi_derived),2)                       AS peak_aqi,

        SUM(CASE WHEN aqi_bucket = 'Good'         THEN 1 ELSE 0 END) AS days_good,
        SUM(CASE WHEN aqi_bucket = 'Satisfactory' THEN 1 ELSE 0 END) AS days_satisfactory,
        SUM(CASE WHEN aqi_bucket = 'Moderate'     THEN 1 ELSE 0 END) AS days_moderate,
        SUM(CASE WHEN aqi_bucket = 'Poor'         THEN 1 ELSE 0 END) AS days_poor,
        SUM(CASE WHEN aqi_bucket = 'Very Poor'    THEN 1 ELSE 0 END) AS days_very_poor,
        SUM(CASE WHEN aqi_bucket = 'Severe'       THEN 1 ELSE 0 END) AS days_severe,
        COUNT(*)                                        AS total_days

    FROM `india_aqi`.`gold_gold`.`fct_pollution_daily`
    WHERE city IS NOT NULL
      -- Exclude city_day: synthetic data (zero nulls, flat values ~250)
      -- causes random rank rotation across Delhi/Kolkata/Bangalore each year.
      -- Archive (1987-2015) has real sensor variance across 304 cities.
      AND data_source = 'archive_1987_2015'
    GROUP BY year, city, state, india_region, data_source

),

ranked AS (

    SELECT
        *,

        -- National rank: 1 = most polluted city that year
        RANK() OVER (PARTITION BY year ORDER BY avg_aqi DESC NULLS LAST)
                                                        AS national_aqi_rank,

        -- Regional rank
        RANK() OVER (PARTITION BY year, india_region ORDER BY avg_aqi DESC NULLS LAST)
                                                        AS regional_aqi_rank,

        -- Per-pollutant ranks
        RANK() OVER (PARTITION BY year ORDER BY avg_rspm  DESC NULLS LAST) AS rspm_rank,
        RANK() OVER (PARTITION BY year ORDER BY avg_no2   DESC NULLS LAST) AS no2_rank,
        RANK() OVER (PARTITION BY year ORDER BY avg_so2   DESC NULLS LAST) AS so2_rank,
        RANK() OVER (PARTITION BY year ORDER BY avg_pm2_5 DESC NULLS LAST) AS pm25_rank,

        ROUND(100.0 * (days_poor + days_very_poor + days_severe) / NULLIF(total_days,0), 2)
                                                        AS pct_days_bad_air,
        ROUND(100.0 * (days_good + days_satisfactory)             / NULLIF(total_days,0), 2)
                                                        AS pct_days_good_air

    FROM city_annual

)

SELECT
    curr.*,
    
    ROUND(
        100.0 * (curr.avg_aqi - prev.avg_aqi)
        / NULLIF(prev.avg_aqi, 0),
    2)
    AS aqi_yoy_change_pct,
    curr.avg_aqi - prev.avg_aqi                         AS aqi_yoy_change_abs,

    CASE
        WHEN (curr.avg_aqi - prev.avg_aqi) < -10 THEN 'Significantly Improved'
        WHEN (curr.avg_aqi - prev.avg_aqi) < -3  THEN 'Slightly Improved'
        WHEN (curr.avg_aqi - prev.avg_aqi) >  10 THEN 'Significantly Worsened'
        WHEN (curr.avg_aqi - prev.avg_aqi) >  3  THEN 'Slightly Worsened'
        ELSE 'Stable'
    END                                                 AS year_trend

FROM ranked curr
LEFT JOIN ranked prev
       ON curr.city = prev.city
      AND curr.year = prev.year + 1
ORDER BY curr.year DESC, curr.national_aqi_rank
  