
  
    
        create or replace table `india_aqi`.`gold_gold`.`goal2_most_polluted_cities`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- goal2_most_polluted_cities.sql
-- Goal 2: Top 10 most and least polluted cities per decade.



WITH decade_avg AS (

    SELECT
        CASE
            WHEN year BETWEEN 1987 AND 1999 THEN '1987-1999'
            WHEN year BETWEEN 2000 AND 2009 THEN '2000-2009'
            WHEN year BETWEEN 2010 AND 2019 THEN '2010-2019'
            ELSE '2020-present'
        END                                             AS decade,

        city, state, india_region,

        ROUND(AVG(avg_rspm),    2)                      AS avg_rspm,
        ROUND(AVG(avg_pm2_5),   2)                      AS avg_pm2_5,
        ROUND(AVG(avg_no2),     2)                      AS avg_no2,
        ROUND(AVG(avg_so2),     2)                      AS avg_so2,
        ROUND(AVG(aqi_derived), 2)                      AS avg_aqi,
        COUNT(DISTINCT year)                            AS years_of_data

    FROM `india_aqi`.`gold_gold`.`fct_pollution_daily`
    WHERE city IS NOT NULL
      AND data_source = 'archive_1987_2015'
    GROUP BY decade, city, state, india_region

),

ranked AS (

    SELECT
        *,
        RANK() OVER (PARTITION BY decade ORDER BY avg_aqi DESC NULLS LAST) AS dirty_rank,
        RANK() OVER (PARTITION BY decade ORDER BY avg_aqi ASC  NULLS LAST) AS clean_rank
    FROM decade_avg

)

SELECT * FROM ranked
WHERE dirty_rank <= 10 OR clean_rank <= 10
ORDER BY decade, dirty_rank
  