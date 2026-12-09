-- Advanced.sql: Uses every procedure, trigger, view and index once and prints the result.
-- Run: sudo mysql, then  SOURCE Advanced.sql;
USE Wijethunga_23598151;

-- A. STORED PROCEDURES (Procedures.sql)
SELECT '--- A1. sp_country_summary : IN parameters, previous-year sub-query' AS demo;
CALL sp_country_summary('India', 2018, 2026);

SELECT '--- A2. sp_top_markets : IN + OUT parameters (top 5 of 2025)' AS demo;
CALL sp_top_markets(2025, 5, @year_total);
SELECT @year_total AS arrivals_of_all_markets_2025;

SELECT '--- A3. sp_add_arrival : IF/ELSEIF validation, message in an OUT parameter' AS demo;
-- (sp_add_arrival runs its own START TRANSACTION / COMMIT, so the demo row is deleted again
--  below; that delete is logged by trigger trg_arrival_ad)
CALL sp_add_arrival('India', 2026, 4, 1000, @msg);  SELECT @msg AS result;  -- new month: ok
CALL sp_add_arrival('India', 2026, 4, 1000, @msg);  SELECT @msg AS result;  -- duplicate
CALL sp_add_arrival('Atlantis', 2026, 4, 5, @msg);  SELECT @msg AS result;  -- unknown country
CALL sp_add_arrival('India', 2026, 13, 5, @msg);    SELECT @msg AS result;  -- bad month
CALL sp_add_arrival('India', 2026, 5, -5, @msg);    SELECT @msg AS result;  -- negative value
DELETE FROM arrival_record
WHERE  country_id = (SELECT country_id FROM country WHERE country_name = 'India')
  AND  record_year = 2026 AND record_month = 4;

SELECT '--- A4. sp_month_report : CURSOR + LOOP + user-defined variable (year 2024)' AS demo;
CALL sp_month_report(2024);
SELECT @running_total AS session_variable_after_loop;

-- B. TRIGGERS (Triggers.sql)
-- A procedure with a CONTINUE HANDLER (lecture L07) runs the statements, so a refused statement does not stop the script.
SELECT '--- B. triggers' AS demo;

DROP PROCEDURE IF EXISTS sp_trigger_demo;
DELIMITER $$
CREATE PROCEDURE sp_trigger_demo ()
BEGIN
    DECLARE v_failed  INT DEFAULT 0;
    DECLARE v_outcome VARCHAR(10);
    DECLARE v_c       INT;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_failed = 1;

    SELECT country_id INTO v_c FROM country WHERE country_name = 'Japan';
    START TRANSACTION;

    -- B1. BEFORE INSERT : a month in the future is rejected
    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2099, 12, 10, 9);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'B1 future month (trg_arrival_bi)' AS test, v_outcome AS outcome;

    -- B2. BEFORE INSERT : the year must match the workbook (source 9 covers 2026, not 2025)
    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2025, 1, 10, 9);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'B2 year differs from the data source (trg_arrival_bi)' AS test, v_outcome AS outcome;

    -- B3. BEFORE UPDATE : the key columns cannot be changed
    SET v_failed = 0;
    UPDATE arrival_record SET record_month = 12
    WHERE  country_id = v_c AND record_year = 2026 AND record_month = 3;
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'B3 change the key (trg_arrival_bu)' AS test, v_outcome AS outcome;

    -- B4. BEFORE UPDATE : a record cannot be moved to the workbook of another year
    SET v_failed = 0;
    UPDATE arrival_record SET source_id = 1
    WHERE  country_id = v_c AND record_year = 2026 AND record_month = 3;
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'B4 move to another year''s source (trg_arrival_bu)' AS test, v_outcome AS outcome;

    -- B5. AFTER UPDATE : a corrected value is logged in arrival_audit
    UPDATE arrival_record SET arrivals = arrivals + 500
    WHERE  country_id = v_c AND record_year = 2026 AND record_month = 3;

    -- B6. AFTER DELETE : a deleted record is kept in arrival_audit
    DELETE FROM arrival_record
    WHERE  country_id = v_c AND record_year = 2026 AND record_month = 6;

    SELECT audit_id, action_type, country_id, record_year, record_month, old_value, new_value
    FROM   arrival_audit
    ORDER  BY audit_id;

    ROLLBACK;   -- the data changes AND their audit rows disappear together
END$$
DELIMITER ;

CALL sp_trigger_demo();
DROP PROCEDURE sp_trigger_demo;
SELECT COUNT(*) AS arrival_rows_after_rollback FROM arrival_record;   -- 700 again

-- C. VIEWS (Views.sql)
SELECT '--- C1. v_country_month : 4-table join view with the derived avg_daily_arrivals' AS demo;
SELECT country_name, subregion, continent, record_year, month_name, monsoon, arrivals, avg_daily_arrivals
FROM   v_country_month
WHERE  country_name = 'United Kingdom' AND record_year = 2025
ORDER  BY record_month;

SELECT '--- C2. v_country_year_total : yearly total per country (2024, top 5)' AS demo;
SELECT country_name, months_reported, total_arrivals
FROM   v_country_year_total
WHERE  record_year = 2024
ORDER  BY total_arrivals DESC
LIMIT  5;

SELECT '--- C3. v_yearly_growth : view built on a view (self join on year - 1)' AS demo;
SELECT country_name, record_year, months_reported, total_arrivals, prev_year_arrivals, growth_pct
FROM   v_yearly_growth
WHERE  country_name = 'China'
ORDER  BY record_year;

SELECT '--- C4. v_month_profile : aggregate view by calendar month and monsoon season (2023)' AS demo;
SELECT record_month, month_name, monsoon, markets_reporting, total_arrivals, arrivals_per_day
FROM   v_month_profile
WHERE  record_year = 2023
ORDER  BY record_month;

-- D. INDEXES : EXPLAIN shows idx_arrival_year_month used for a year/month filter, and a full
--    scan (type ALL) for a filter on note, which no index covers
SELECT '--- D. indexes' AS demo;
EXPLAIN SELECT country_id, arrivals FROM arrival_record WHERE record_year = 2024 AND record_month = 12;
EXPLAIN SELECT country_id, arrivals FROM arrival_record WHERE note = 'test row';

SELECT 'Advanced.sql finished - arrival_record unchanged (700 rows)' AS demo;
