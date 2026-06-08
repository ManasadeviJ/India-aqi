
  
    
        create or replace table `india_aqi`.`gold_gold`.`goal5_who_health_impact`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- goal5_who_health_impact.sql
-- Goal 5: Days above WHO and CPCB safe limits per city per year.
-- No external data needed — derived from pollutant values + who_thresholds seed.
-- Answers: How many days/year does Delhi exceed WHO PM2.5 safe limit?
-- Which state has the highest % of "Unhealthy" days?



WITH daily AS (

    SELECT
        year,
        city,
        state,
        india_region,
        data_source,
        season,
        aqi_bucket,
        who_health_risk,
        avg_pm2_5,
        avg_rspm,
        avg_no2,
        avg_so2,
        pollution_date

    FROM `india_aqi`.`gold_gold`.`fct_pollution_daily`
    WHERE city IS NOT NULL

),

-- Pull WHO and CPCB limits from seed file
-- Using hardcoded values here matches seed data and avoids complex joins
city_year_health AS (

    SELECT
        year,
        city,
        state,
        india_region,
        data_source,
        COUNT(*)                                        AS total_days,

        -- ── AQI bucket day counts ──
        SUM(CASE WHEN aqi_bucket = 'Good'         THEN 1 ELSE 0 END) AS days_good,
        SUM(CASE WHEN aqi_bucket = 'Satisfactory' THEN 1 ELSE 0 END) AS days_satisfactory,
        SUM(CASE WHEN aqi_bucket = 'Moderate'     THEN 1 ELSE 0 END) AS days_moderate,
        SUM(CASE WHEN aqi_bucket = 'Poor'         THEN 1 ELSE 0 END) AS days_poor,
        SUM(CASE WHEN aqi_bucket = 'Very Poor'    THEN 1 ELSE 0 END) AS days_very_poor,
        SUM(CASE WHEN aqi_bucket = 'Severe'       THEN 1 ELSE 0 END) AS days_severe,

        -- ── WHO PM2.5 limits (µg/m³) ──
        -- WHO 24hr limit = 15 µg/m³
        -- WHO annual limit = 5 µg/m³
        SUM(CASE WHEN avg_pm2_5 > 15  THEN 1 ELSE 0 END) AS days_pm25_above_who_24hr,
        SUM(CASE WHEN avg_pm2_5 > 60  THEN 1 ELSE 0 END) AS days_pm25_above_cpcb_24hr,
        ROUND(AVG(avg_pm2_5), 2)                          AS annual_avg_pm2_5,

        -- ── CPCB RSPM (PM10 proxy) limits ──
        -- CPCB 24hr = 100 µg/m³
        -- WHO 24hr  = 45 µg/m³
        SUM(CASE WHEN avg_rspm > 45  THEN 1 ELSE 0 END) AS days_rspm_above_who,
        SUM(CASE WHEN avg_rspm > 100 THEN 1 ELSE 0 END) AS days_rspm_above_cpcb,
        ROUND(AVG(avg_rspm), 2)                          AS annual_avg_rspm,

        -- ── NO2 limits ──
        -- WHO annual = 10 µg/m³  (very strict)
        -- CPCB 24hr  = 80 µg/m³
        SUM(CASE WHEN avg_no2 > 10 THEN 1 ELSE 0 END)  AS days_no2_above_who,
        SUM(CASE WHEN avg_no2 > 80 THEN 1 ELSE 0 END)  AS days_no2_above_cpcb,
        ROUND(AVG(avg_no2), 2)                          AS annual_avg_no2,

        -- ── WHO health risk day counts ──
        SUM(CASE WHEN who_health_risk = 'Safe'      THEN 1 ELSE 0 END) AS days_safe,
        SUM(CASE WHEN who_health_risk = 'Moderate'  THEN 1 ELSE 0 END) AS days_moderate_risk,
        SUM(CASE WHEN who_health_risk = 'Unhealthy' THEN 1 ELSE 0 END) AS days_unhealthy

    FROM daily
    GROUP BY year, city, state, india_region, data_source

),

deduped AS (

    SELECT *
    FROM (

        SELECT
            *,
            ROW_NUMBER() OVER (
                PARTITION BY city, year
                ORDER BY
                    CASE
                        WHEN data_source = 'city_day_2015_2024' THEN 1
                        ELSE 2
                    END
            ) AS rn

        FROM city_year_health

    ) x

    WHERE rn = 1

)

SELECT
    *,

    -- ── % calculations ──
    ROUND(100.0 * days_pm25_above_who_24hr / NULLIF(total_days, 0), 1)
                                            AS pct_days_pm25_above_who,
    ROUND(100.0 * days_rspm_above_cpcb     / NULLIF(total_days, 0), 1)
                                            AS pct_days_rspm_above_cpcb,
    ROUND(100.0 * days_no2_above_who       / NULLIF(total_days, 0), 1)
                                            AS pct_days_no2_above_who,
    ROUND(100.0 * days_unhealthy           / NULLIF(total_days, 0), 1)
                                            AS pct_days_unhealthy,
    ROUND(100.0 * (days_poor + days_very_poor + days_severe) / NULLIF(total_days, 0), 1)
                                            AS pct_days_bad_aqi,
    ROUND(100.0 * (days_good + days_satisfactory) / NULLIF(total_days, 0), 1)
                                            AS pct_days_good_aqi,

    -- ── Overall health risk grade for the year ──
    CASE
        WHEN ROUND(100.0 * days_unhealthy / NULLIF(total_days,0), 1) > 50
             THEN 'Critical — majority of year unhealthy'
        WHEN ROUND(100.0 * days_unhealthy / NULLIF(total_days,0), 1) > 25
             THEN 'Severe — quarter of year unhealthy'
        WHEN ROUND(100.0 * days_unhealthy / NULLIF(total_days,0), 1) > 10
             THEN 'Concerning — occasional unhealthy days'
        ELSE 'Manageable'
    END                                     AS annual_health_grade


FROM deduped
ORDER BY year DESC, pct_days_unhealthy DESC
  