-- Views.sql: Four views (v_country_month, v_country_year_total, v_yearly_growth, v_month_profile) and two indexes.
-- Run: sudo mysql, then  SOURCE Views.sql;
USE Wijethunga_23598151;

DROP VIEW IF EXISTS v_month_profile;
DROP VIEW IF EXISTS v_yearly_growth;
DROP VIEW IF EXISTS v_country_year_total;
DROP VIEW IF EXISTS v_country_month;

-- days_in_month : 28 for February is raised to 29 in leap years (year divisible by 4, which is correct for
-- 2000 - 2099).
CREATE VIEW v_country_month AS
SELECT c.country_id,
       c.country_name,
       sr.region_name   AS subregion,
       ct.region_name   AS continent,
       a.record_year,
       a.record_month,
       m.month_name,
       m.quarter_no,
       m.monsoon,
       m.days_in_month + (m.month_no = 2 AND MOD(a.record_year, 4) = 0) AS days_in_month,
       a.arrivals,
       ROUND(a.arrivals / (m.days_in_month + (m.month_no = 2 AND MOD(a.record_year, 4) = 0)), 1)
                        AS avg_daily_arrivals
FROM   arrival_record a
JOIN   country   c  ON c.country_id  = a.country_id
JOIN   region    sr ON sr.region_id  = c.region_id
JOIN   region    ct ON ct.region_id  = sr.parent_region_id
JOIN   month_ref m  ON m.month_no    = a.record_month;

CREATE VIEW v_country_year_total AS
SELECT country_id,
       country_name,
       subregion,
       continent,
       record_year,
       COUNT(*)        AS months_reported,
       SUM(arrivals)   AS total_arrivals
FROM   v_country_month
GROUP  BY country_id, country_name, subregion, continent, record_year;

-- Growth = (this year - previous year) / previous year. The previous year is found by joining the view with
-- itself on record_year - 1 (LEFT OUTER JOIN keeps the first year, growth NULL).
CREATE VIEW v_yearly_growth AS
SELECT cur.country_name,
       cur.record_year,
       cur.months_reported,
       cur.total_arrivals,
       prev.total_arrivals AS prev_year_arrivals,
       ROUND(100 * (cur.total_arrivals - prev.total_arrivals) / prev.total_arrivals, 1) AS growth_pct
FROM   v_country_year_total cur
LEFT OUTER JOIN v_country_year_total prev
       ON prev.country_id = cur.country_id AND prev.record_year = cur.record_year - 1;

CREATE VIEW v_month_profile AS
SELECT record_year,
       record_month,
       month_name,
       monsoon,
       COUNT(*)                   AS markets_reporting,
       SUM(arrivals)              AS total_arrivals,
       ROUND(SUM(arrivals) / days_in_month, 0) AS arrivals_per_day
FROM   v_country_month
GROUP  BY record_year, record_month, month_name, monsoon, days_in_month;

-- Index for queries that filter on year and month only; the primary key starts with country_id and cannot be used for them.
CREATE INDEX idx_arrival_year_month ON arrival_record (record_year, record_month, arrivals);

-- Supports the join country -> region used by every regional query
CREATE INDEX idx_country_region ON country (region_id, country_name);
