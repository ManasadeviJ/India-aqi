
  
    
        create or replace table `india_aqi`.`gold_gold`.`fct_pollution_daily`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- fct_pollution_daily.sql
-- Central fact table. One row per city per day.
-- Reads directly from silver Delta tables via source() — no staging layer.
-- UNIONs archive (1987-2015) and city_day (2015-2024) into one timeline.
-- Everything else (goals 1,2,3,5) builds on top of this with ref().



WITH archive AS (

    -- ── archive: multiple stations per city per day → average them ──
    SELECT
        pollution_date,
        YEAR(pollution_date)                          AS year,
        MONTH(pollution_date)                         AS month,
        QUARTER(pollution_date)                       AS quarter,
        
    CASE
        WHEN MONTH(pollution_date) IN (10, 11, 12, 1, 2) THEN 'Winter'
        WHEN MONTH(pollution_date) IN (3, 4, 5)           THEN 'Summer'
        WHEN MONTH(pollution_date) IN (6, 7, 8, 9)        THEN 'Monsoon'
        ELSE 'Unknown'
    END
   AS season,
        city,
        state,
        area_type,
        'archive_1987_2015'                             AS data_source,
        pm25_monitoring_era,

        ROUND(
    AVG(CASE WHEN so2 > 0 THEN so2 ELSE NULL END)
,   2)               AS avg_so2,
        ROUND(
    AVG(CASE WHEN no2 > 0 THEN no2 ELSE NULL END)
,   2)               AS avg_no2,
        ROUND(
    AVG(CASE WHEN rspm > 0 THEN rspm ELSE NULL END)
,  2)               AS avg_rspm,
        ROUND(
    AVG(CASE WHEN spm > 0 THEN spm ELSE NULL END)
,   2)               AS avg_spm,
        ROUND(
    AVG(CASE WHEN pm2_5 > 0 THEN pm2_5 ELSE NULL END)
, 2)               AS avg_pm2_5,
        NULL                                            AS avg_pm10,
        NULL                                            AS avg_co,
        NULL                                            AS avg_o3,
        NULL                                            AS avg_nh3,

        -- Derive AQI from rspm using CPCB sub-index formula
        -- (archive has no AQI column — rspm is the best proxy)
        CASE
            WHEN AVG(rspm) IS NULL   THEN NULL
            WHEN AVG(rspm) <= 30     THEN ROUND(AVG(rspm) * 50.0 / 30, 0)
            WHEN AVG(rspm) <= 60     THEN ROUND(50  + (AVG(rspm) - 30)  * 50.0 / 30,  0)
            WHEN AVG(rspm) <= 90     THEN ROUND(100 + (AVG(rspm) - 60)  * 100.0 / 30, 0)
            WHEN AVG(rspm) <= 120    THEN ROUND(200 + (AVG(rspm) - 90)  * 100.0 / 30, 0)
            WHEN AVG(rspm) <= 250    THEN ROUND(300 + (AVG(rspm) - 120) * 100.0 / 130,0)
            ELSE ROUND(
                LEAST(
                    400 + ((AVG(rspm) - 250) * 100.0 / 250),
                    500
                ),
            0)
        END                                             AS aqi_derived,

        COUNT(*)                                        AS station_count,
        SUM(CASE WHEN rspm_is_outlier THEN 1 ELSE 0 END) AS outlier_count

    FROM `india_aqi`.`silver`.`clean_cpcb_archive`
    WHERE NOT (so2 IS NULL AND no2 IS NULL AND rspm IS NULL AND spm IS NULL AND pm2_5 IS NULL)
    GROUP BY pollution_date, city, state, area_type, pm25_monitoring_era

),

city_day AS (

    -- ── city_day: already one row per city per day ──
    SELECT
        pollution_date                                  AS pollution_date,
        pollution_year                                  AS year,
        pollution_month                                 AS month,
        pollution_quarter                               AS quarter,
        season,
        city,
        NULL                                            AS state,
        NULL                                            AS area_type,
        'city_day_2015_2024'                            AS data_source,
        'modern'                                        AS pm25_monitoring_era,

        so2                                             AS avg_so2,
        no2                                             AS avg_no2,
        NULL                                            AS avg_rspm,
        NULL                                            AS avg_spm,
        pm2_5                                           AS avg_pm2_5,
        pm10                                            AS avg_pm10,
        co                                              AS avg_co,
        o3                                              AS avg_o3,
        nh3                                             AS avg_nh3,
        aqi                                             AS aqi_derived,

        1                                               AS station_count,
        0                                               AS outlier_count

    FROM `india_aqi`.`silver`.`clean_city_day`

),

combined AS (
    SELECT * FROM archive
    UNION ALL
    SELECT * FROM city_day
)

SELECT
    c.*,

    -- AQI label from derived numeric AQI
    
    CASE
        WHEN c.aqi_derived IS NULL  THEN 'Unknown'
        WHEN c.aqi_derived <= 50    THEN 'Good'
        WHEN c.aqi_derived <= 100   THEN 'Satisfactory'
        WHEN c.aqi_derived <= 200   THEN 'Moderate'
        WHEN c.aqi_derived <= 300   THEN 'Poor'
        WHEN c.aqi_derived <= 400   THEN 'Very Poor'
        ELSE                             'Severe'
    END
                 AS aqi_bucket,

    -- WHO health risk flag — used by Goal 5
    -- Prefer PM2.5 where available, fall back to rspm
    CASE
        WHEN c.avg_pm2_5 IS NOT NULL AND c.avg_pm2_5 > 60  THEN 'Unhealthy'
        WHEN c.avg_pm2_5 IS NOT NULL AND c.avg_pm2_5 > 15  THEN 'Moderate'
        WHEN c.avg_pm2_5 IS NOT NULL                        THEN 'Safe'
        WHEN c.avg_rspm  IS NOT NULL AND c.avg_rspm  > 100  THEN 'Unhealthy'
        WHEN c.avg_rspm  IS NOT NULL AND c.avg_rspm  > 60   THEN 'Moderate'
        WHEN c.avg_rspm  IS NOT NULL                        THEN 'Safe'
        ELSE 'Unknown'
    END                                                 AS who_health_risk,

    -- Region grouping — used by Goal 2 state comparison
    CASE
        WHEN c.state IN ('Delhi','Haryana','Punjab','Uttar Pradesh','Rajasthan',
                         'Himachal Pradesh','Uttarakhand','Chandigarh')
             THEN 'North India'
        WHEN c.state IN ('Maharashtra','Gujarat','Goa')
             THEN 'West India'
        WHEN c.state IN ('Tamil Nadu','Karnataka','Kerala',
                         'Andhra Pradesh','Telangana','Puducherry')
             THEN 'South India'
        WHEN c.state IN ('West Bengal','Odisha','Bihar','Jharkhand',
                         'Chhattisgarh','Assam','Meghalaya','Manipur',
                         'Mizoram','Nagaland','Tripura','Arunachal Pradesh','Sikkim')
             THEN 'East/Northeast India'
        WHEN c.state IN ('Madhya Pradesh')
             THEN 'Central India'
        ELSE 'Other'
    END                                                 AS india_region,

    -- Join dim_date for stubble burning flag and fiscal year
    d.india_fiscal_year,
    d.is_stubble_burning_season,
    d.monitoring_era

FROM combined c
LEFT JOIN `india_aqi`.`gold_gold`.`dim_date` d ON c.pollution_date = d.full_date
  