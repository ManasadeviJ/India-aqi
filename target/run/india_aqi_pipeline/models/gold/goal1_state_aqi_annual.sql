
  
    
        create or replace table `india_aqi`.`gold_gold`.`goal1_state_aqi_annual`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- goal1_state_aqi_annual.sql
-- Goal 1: Annual pollution per state with year-over-year change.
-- Answers: Did India's air get cleaner? Which states improved? Which worsened?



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

        
    ROUND(
        100.0 * SUM(CASE WHEN avg_rspm > 100 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_rspm), 0),
    2)
         AS pct_days_rspm_above_cpcb,
        
    ROUND(
        100.0 * SUM(CASE WHEN avg_rspm > 45 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_rspm), 0),
    2)
         AS pct_days_rspm_above_who,
        
    ROUND(
        100.0 * SUM(CASE WHEN avg_pm2_5 > 60 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_pm2_5), 0),
    2)
         AS pct_days_pm25_above_cpcb,
        
    ROUND(
        100.0 * SUM(CASE WHEN avg_pm2_5 > 15 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_pm2_5), 0),
    2)
         AS pct_days_pm25_above_who,
        
    ROUND(
        100.0 * SUM(CASE WHEN avg_no2 > 80 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_no2), 0),
    2)
         AS pct_days_no2_above_cpcb,

        COUNT(DISTINCT city)                            AS cities_monitored,
        COUNT(*)                                        AS total_records

    FROM `india_aqi`.`gold_gold`.`fct_pollution_daily`
    WHERE state IS NOT NULL
      AND data_source = 'archive_1987_2015'
    GROUP BY year, state, india_region, data_source

),

with_yoy AS (

    SELECT
        curr.*,

        
    ROUND(
        100.0 * (curr.avg_rspm - prev.avg_rspm)
        / NULLIF(prev.avg_rspm, 0),
    2)
 AS rspm_yoy_pct,
        
    ROUND(
        100.0 * (curr.avg_no2 - prev.avg_no2)
        / NULLIF(prev.avg_no2, 0),
    2)
 AS no2_yoy_pct,
        
    ROUND(
        100.0 * (curr.avg_so2 - prev.avg_so2)
        / NULLIF(prev.avg_so2, 0),
    2)
 AS so2_yoy_pct,
        
    ROUND(
        100.0 * (curr.avg_pm2_5 - prev.avg_pm2_5)
        / NULLIF(prev.avg_pm2_5, 0),
    2)
 AS pm25_yoy_pct,
        
    ROUND(
        100.0 * (curr.avg_aqi - prev.avg_aqi)
        / NULLIF(prev.avg_aqi, 0),
    2)
 AS aqi_yoy_pct,

        CASE
            WHEN 
    ROUND(
        100.0 * (curr.avg_aqi - prev.avg_aqi)
        / NULLIF(prev.avg_aqi, 0),
    2)
 < -5 THEN 'Improving'
            WHEN 
    ROUND(
        100.0 * (curr.avg_aqi - prev.avg_aqi)
        / NULLIF(prev.avg_aqi, 0),
    2)
 >  5 THEN 'Worsening'
            ELSE 'Stable'
        END                                                  AS trend_direction

    FROM base curr
    LEFT JOIN base prev
           ON curr.state = prev.state
          AND curr.year  = prev.year + 1

)

SELECT * FROM with_yoy
ORDER BY year, state
  