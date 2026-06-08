
  
    
        create or replace table `india_aqi`.`gold_gold`.`goal2_area_type_comparison`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- goal2_area_type_comparison.sql
-- Goal 2: Industrial vs Residential vs Sensitive area pollution gap.
-- Only archive has area_type — this is unique to the CPCB historical data.



WITH area_annual AS (

    SELECT
        year, state, india_region, area_type,

        ROUND(AVG(avg_so2),    2)                       AS avg_so2,
        ROUND(AVG(avg_no2),    2)                       AS avg_no2,
        ROUND(AVG(avg_rspm),   2)                       AS avg_rspm,
        ROUND(AVG(aqi_derived),2)                       AS avg_aqi,
        COUNT(DISTINCT city)                            AS city_count

    FROM `india_aqi`.`gold_gold`.`fct_pollution_daily`
    WHERE area_type IS NOT NULL
      AND area_type != 'Unknown'
      AND state IS NOT NULL
    GROUP BY year, state, india_region, area_type

),

pivoted AS (

    SELECT
        year, state, india_region,

        MAX(CASE WHEN area_type='Industrial'  THEN avg_aqi  END) AS industrial_aqi,
        MAX(CASE WHEN area_type='Residential' THEN avg_aqi  END) AS residential_aqi,
        MAX(CASE WHEN area_type='Sensitive'   THEN avg_aqi  END) AS sensitive_aqi,

        MAX(CASE WHEN area_type='Industrial'  THEN avg_rspm END) AS industrial_rspm,
        MAX(CASE WHEN area_type='Residential' THEN avg_rspm END) AS residential_rspm,

        MAX(CASE WHEN area_type='Industrial'  THEN avg_no2  END) AS industrial_no2,
        MAX(CASE WHEN area_type='Residential' THEN avg_no2  END) AS residential_no2

    FROM area_annual
    GROUP BY year, state, india_region

)

SELECT
    *,
    ROUND(industrial_aqi  - residential_aqi, 2)        AS industrial_vs_residential_gap,
    ROUND(sensitive_aqi   - residential_aqi, 2)        AS sensitive_vs_residential_gap,
    CASE
        WHEN (industrial_aqi - residential_aqi) > 50 THEN 'Industrial zone major concern'
        WHEN (industrial_aqi - residential_aqi) > 20 THEN 'Industrial zone moderate concern'
        ELSE 'Low gap'
    END                                                AS industrial_risk_label
FROM pivoted
ORDER BY year DESC, state
  