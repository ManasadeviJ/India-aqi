
  
    
        create or replace table `india_aqi`.`gold_gold`.`goal3_seasonal_pattern`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- goal3_seasonal_pattern.sql
-- Goal 3: Winter vs Summer vs Monsoon per city, per year.
-- IMPORTANT: seasonal signal comes from archive rspm (real data).
-- city_day PM2.5 is flat ~250 across all seasons = synthetic, not used.
-- Answers: How much worse is Winter? Does Monsoon clean the air?



WITH seasonal_avg AS (

    SELECT
        city,
        state,
        india_region,
        season,
        year,

        ROUND(AVG(avg_rspm),    2)                      AS avg_rspm,
        ROUND(AVG(avg_pm2_5),   2)                      AS avg_pm2_5,
        ROUND(AVG(avg_no2),     2)                      AS avg_no2,
        ROUND(AVG(avg_so2),     2)                      AS avg_so2,
        ROUND(AVG(aqi_derived), 2)                      AS avg_aqi,
        COUNT(*)                                        AS days_count

    FROM `india_aqi`.`gold_gold`.`fct_pollution_daily`
    WHERE city IS NOT NULL
      AND season != 'Unknown'
      AND data_source = 'archive_1987_2015'             -- real seasonal data only
    GROUP BY city, state, india_region, season, year

),

-- Pivot the 3 seasons into columns — one row per city per year
pivoted AS (

    SELECT
        city,
        state,
        india_region,
        year,

        MAX(CASE WHEN season = 'Winter'  THEN avg_aqi  END) AS winter_avg_aqi,
        MAX(CASE WHEN season = 'Summer'  THEN avg_aqi  END) AS summer_avg_aqi,
        MAX(CASE WHEN season = 'Monsoon' THEN avg_aqi  END) AS monsoon_avg_aqi,

        MAX(CASE WHEN season = 'Winter'  THEN avg_rspm END) AS winter_avg_rspm,
        MAX(CASE WHEN season = 'Summer'  THEN avg_rspm END) AS summer_avg_rspm,
        MAX(CASE WHEN season = 'Monsoon' THEN avg_rspm END) AS monsoon_avg_rspm,

        MAX(CASE WHEN season = 'Winter'  THEN avg_no2  END) AS winter_avg_no2,
        MAX(CASE WHEN season = 'Monsoon' THEN avg_no2  END) AS monsoon_avg_no2,

        MAX(CASE WHEN season = 'Winter'  THEN days_count END) AS winter_days,
        MAX(CASE WHEN season = 'Monsoon' THEN days_count END) AS monsoon_days

    FROM seasonal_avg
    GROUP BY city, state, india_region, year

)

SELECT
    *,

    -- How many times worse is winter vs monsoon?
    ROUND(winter_avg_aqi / NULLIF(monsoon_avg_aqi, 0), 2)  AS winter_monsoon_ratio,

    -- % improvement monsoon brings over winter
    ROUND(
        100.0 * (winter_avg_aqi - monsoon_avg_aqi)
        / NULLIF(winter_avg_aqi, 0),
    2)                                                      AS monsoon_cleaning_pct,

    -- Is Summer worse or better than Monsoon? (dust storms vs rain)
    ROUND(summer_avg_aqi / NULLIF(monsoon_avg_aqi, 0), 2)  AS summer_monsoon_ratio,

    -- Classify how seasonal this city is
    CASE
        WHEN (winter_avg_aqi / NULLIF(monsoon_avg_aqi, 0)) > 2.0
             THEN 'High seasonal swing'
        WHEN (winter_avg_aqi / NULLIF(monsoon_avg_aqi, 0)) > 1.3
             THEN 'Moderate seasonal swing'
        ELSE 'Low seasonal swing'
    END                                                     AS seasonal_sensitivity

FROM pivoted
ORDER BY city, year
  