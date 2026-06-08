
  
    
        create or replace table `india_aqi`.`gold_gold`.`goal2_state_comparison`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- goal2_state_comparison.sql
-- Goal 2: State-level pollution heatmap data.
-- Answers: Which state is worst nationally? 5-year rolling trend.



WITH state_annual AS (

    SELECT
        year, state, india_region, data_source,

        ROUND(AVG(avg_rspm),    2)                      AS avg_rspm,
        ROUND(AVG(avg_no2),     2)                      AS avg_no2,
        ROUND(AVG(avg_so2),     2)                      AS avg_so2,
        ROUND(AVG(avg_pm2_5),   2)                      AS avg_pm2_5,
        ROUND(AVG(aqi_derived), 2)                      AS avg_aqi,
        ROUND(MAX(aqi_derived), 2)                      AS peak_aqi,

        
    ROUND(
        100.0 * SUM(CASE WHEN avg_rspm > 100 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_rspm), 0),
    2)
         AS pct_days_rspm_above_cpcb,
        
    ROUND(
        100.0 * SUM(CASE WHEN avg_pm2_5 > 15 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(avg_pm2_5), 0),
    2)
         AS pct_days_pm25_above_who,

        COUNT(DISTINCT city)                            AS cities_monitored

    FROM `india_aqi`.`gold_gold`.`fct_pollution_daily`
    WHERE state IS NOT NULL
      AND data_source = 'archive_1987_2015'
    GROUP BY year, state, india_region, data_source

)

SELECT
    *,

    -- 5-year rolling average — smooths out single bad years
    ROUND(AVG(avg_aqi) OVER (
        PARTITION BY state
        ORDER BY year
        ROWS BETWEEN 4 PRECEDING AND CURRENT ROW
    ), 2)                                               AS aqi_5yr_rolling,

    -- National rank: 1 = most polluted state that year
    RANK() OVER (PARTITION BY year ORDER BY avg_aqi DESC NULLS LAST)
                                                        AS national_rank

FROM state_annual
ORDER BY year DESC, national_rank
  