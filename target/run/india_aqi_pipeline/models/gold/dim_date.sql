
  
    
        create or replace table `india_aqi`.`gold_gold`.`dim_date`
      
      
    using delta
  
      
      
      
      
      
      
      
      as
      -- dim_date.sql
-- Why this file exists: every goal model needs season (Winter/Summer/Monsoon),
-- fiscal year, and stubble burning flag by date. Instead of repeating that
-- CASE WHEN logic in 8 models, we generate it once here and join.
-- Goal models join to dim_date using full_date



WITH date_spine AS (
    SELECT EXPLODE(
        SEQUENCE(DATE '1987-01-01', DATE '2030-12-31', INTERVAL 1 DAY)
    ) AS full_date
)

SELECT
    full_date,
    YEAR(full_date)                                     AS year,
    MONTH(full_date)                                    AS month,
    DAY(full_date)                                      AS day,
    QUARTER(full_date)                                  AS quarter,
    DATE_FORMAT(full_date, 'MMMM')                      AS month_name,
    DATE_FORMAT(full_date, 'yyyy-MM')                   AS year_month,

    -- India seasons
    
    CASE
        WHEN MONTH(full_date) IN (10, 11, 12, 1, 2) THEN 'Winter'
        WHEN MONTH(full_date) IN (3, 4, 5)           THEN 'Summer'
        WHEN MONTH(full_date) IN (6, 7, 8, 9)        THEN 'Monsoon'
        ELSE 'Unknown'
    END
               AS india_season,

    -- India fiscal year: April → March
    CASE
        WHEN MONTH(full_date) >= 4
        THEN CONCAT(YEAR(full_date), '-', YEAR(full_date) + 1)
        ELSE CONCAT(YEAR(full_date) - 1, '-', YEAR(full_date))
    END                                                 AS india_fiscal_year,

    -- Monitoring era — what instruments were available
    CASE
        WHEN YEAR(full_date) < 2000  THEN 'pre_2000'
        WHEN YEAR(full_date) < 2010  THEN '2000_2009'
        WHEN YEAR(full_date) < 2020  THEN '2010_2019'
        ELSE '2020_present'
    END                                                 AS monitoring_era,

    -- PM2.5 available reliably only post-2010 in India
    YEAR(full_date) >= 2010                             AS pm25_era,

    -- Oct–Nov = stubble burning season (Punjab/Haryana crop residue fires)
    MONTH(full_date) IN (10, 11)                        AS is_stubble_burning_season

FROM date_spine
  