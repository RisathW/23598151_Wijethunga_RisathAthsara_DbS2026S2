-- Queries.sql: Part 3 queries: Q1-Q5 (level 1, single table) and Q6-Q10 (level 2, joins and sub-queries).
-- Run: sudo mysql, then  SOURCE Queries.sql;
USE Wijethunga_23598151;

-- LEVEL 1

-- Q1. Which single country-months brought more than 50,000 arrivals in 2019 or later, with the average per
-- day?
SELECT c.country_name,
       a.record_year,
       a.record_month,
       a.arrivals,
       ROUND(a.arrivals / (m.days_in_month + (m.month_no = 2 AND MOD(a.record_year, 4) = 0)), 1)
           AS avg_daily_arrivals
FROM   arrival_record a
JOIN   country   c ON c.country_id = a.country_id
JOIN   month_ref m ON m.month_no   = a.record_month
WHERE  a.record_year >= 2019
  AND  a.arrivals    >  50000
ORDER  BY a.arrivals DESC;

-- Q2. Which market names contain the word "Island", with a
--     ready-to-print label?   (LIKE, CONCAT, ORDER BY)
SELECT country_id,
       country_name,
       CONCAT('Island market: ', country_name) AS label
FROM   country
WHERE  country_name LIKE '%Island%'
ORDER  BY country_name;

-- Q3. Display labels for the calendar months: quarter label, season and length of the month.
--     (string function CONCAT, ORDER BY)
SELECT month_no,
       CONCAT('Q', quarter_no, ' (', month_name, ')')           AS quarter_label,
       CONCAT(month_name, ' has ', days_in_month, ' days')      AS length_text,
       monsoon                                                  AS monsoon_season
FROM   month_ref
ORDER  BY month_no;

-- Q4. How old is each data source and how complete is it?
SELECT source_id,
       coverage_year,
       months_covered,
       12 - months_covered                              AS months_missing,
       DATE_FORMAT(CURDATE(), '%Y') - coverage_year     AS years_ago,
       DATE_FORMAT(retrieved_date, '%d %b %Y')          AS retrieved,
       DATEDIFF(CURDATE(), retrieved_date)              AS days_since_retrieval
FROM   data_source
ORDER  BY coverage_year DESC;

-- Q5. Markets whose name starts with 'U' and contains a space or hyphen, with the number of months for
-- which they reported arrivals and the busiest single month.
SELECT c.country_name,
       COUNT(*)            AS months_reported,
       MIN(a.record_year)  AS first_year,
       MAX(a.record_year)  AS last_year,
       MAX(a.arrivals)     AS busiest_month_arrivals
FROM   country c
JOIN   arrival_record a ON a.country_id = c.country_id
WHERE  c.country_name LIKE 'U%'
  AND  (c.country_name LIKE '% %' OR c.country_name LIKE '%-%')
GROUP  BY c.country_id, c.country_name
ORDER  BY months_reported DESC, c.country_name;

-- LEVEL 2

-- Q6. How many tourists did each sub-region send in 2019 (the last "normal" year before the pandemic) and
-- what share of all arrivals is that?
SELECT ct.region_name       AS continent,
       sr.region_name       AS subregion,
       SUM(a.arrivals)      AS arrivals_2019,
       ROUND(100 * SUM(a.arrivals) /
             (SELECT SUM(arrivals) FROM arrival_record WHERE record_year = 2019), 2) AS pct_of_total
FROM   arrival_record a
JOIN   country c  ON c.country_id = a.country_id
JOIN   region  sr ON sr.region_id = c.region_id
JOIN   region  ct ON ct.region_id = sr.parent_region_id
WHERE  a.record_year = 2019
GROUP  BY ct.region_id, ct.region_name, sr.region_id, sr.region_name
ORDER  BY arrivals_2019 DESC;

-- Q7. How has each sub-region's demand recovered?
SELECT ct.region_name              AS continent,
       sr.region_name              AS subregion,
       SUM(y19.arrivals)           AS arrivals_2019,
       SUM(y24.arrivals)           AS arrivals_2024,
       ROUND(100 * (SUM(y24.arrivals) - SUM(y19.arrivals)) / SUM(y19.arrivals), 1) AS pct_change
FROM   arrival_record y19
JOIN   arrival_record y24 ON  y24.country_id   = y19.country_id
                          AND y24.record_month = y19.record_month
JOIN   country c  ON c.country_id = y19.country_id
JOIN   region  sr ON sr.region_id = c.region_id
JOIN   region  ct ON ct.region_id = sr.parent_region_id
WHERE  y19.record_year = 2019
  AND  y24.record_year = 2024
GROUP  BY ct.region_id, ct.region_name, sr.region_id, sr.region_name
ORDER  BY pct_change DESC;

-- Q8. Which markets sent more tourists in December 2024 than the average market of their
--     own sub-region sent in that month?   (correlated sub-query with AVG)
SELECT c.country_name,
       sr.region_name  AS subregion,
       a.arrivals      AS arrivals_dec_2024
FROM   arrival_record a
JOIN   country c  ON c.country_id = a.country_id
JOIN   region  sr ON sr.region_id = c.region_id
WHERE  a.record_year  = 2024
  AND  a.record_month = 12
  AND  a.arrivals > (SELECT AVG(a2.arrivals)
                     FROM   arrival_record a2
                     JOIN   country c2 ON c2.country_id = a2.country_id
                     WHERE  a2.record_year  = 2024
                       AND  a2.record_month = 12
                       AND  c2.region_id    = c.region_id)
ORDER  BY sr.region_name, a.arrivals DESC;

-- Q9. How seasonal is each continent?
SELECT ct.region_name  AS continent,
       m.monsoon       AS season,
       SUM(a.arrivals) AS arrivals_2024,
       ROUND(100 * SUM(a.arrivals) /
             (SELECT SUM(a2.arrivals)
              FROM   arrival_record a2
              JOIN   country c2  ON c2.country_id = a2.country_id
              JOIN   region  sr2 ON sr2.region_id = c2.region_id
              WHERE  a2.record_year = 2024
                AND  sr2.parent_region_id = ct.region_id), 1) AS pct_of_continent
FROM   arrival_record a
JOIN   month_ref m  ON m.month_no   = a.record_month
JOIN   country   c  ON c.country_id = a.country_id
JOIN   region    sr ON sr.region_id = c.region_id
JOIN   region    ct ON ct.region_id = sr.parent_region_id
WHERE  a.record_year = 2024
GROUP  BY ct.region_id, ct.region_name, m.monsoon
ORDER  BY ct.region_name, arrivals_2024 DESC;

-- Q10. How much do the regional and political blocs contribute?
SELECT b.bloc_code,
       b.bloc_type,
       a.record_year,
       (SELECT COUNT(*) FROM country_bloc cb2 WHERE cb2.bloc_id = b.bloc_id) AS member_countries,
       SUM(a.arrivals)                                                     AS arrivals,
       ROUND(100 * SUM(a.arrivals) /
             (SELECT SUM(arrivals) FROM arrival_record
              WHERE  record_year = a.record_year), 1)                      AS pct_of_year
FROM   bloc b
JOIN   country_bloc cb  ON cb.bloc_id    = b.bloc_id
JOIN   arrival_record a ON a.country_id  = cb.country_id
WHERE  a.record_year IN (2019, 2024)
GROUP  BY b.bloc_id, b.bloc_code, b.bloc_type, a.record_year
ORDER  BY a.record_year, arrivals DESC;
