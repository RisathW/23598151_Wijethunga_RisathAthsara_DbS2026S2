-- Constraints.sql: Tries to break every constraint and trigger rule; REJECTED means the rule worked.
-- Run: sudo mysql, then  SOURCE Constraints.sql;  (changes are rolled back)
USE Wijethunga_23598151;

DROP PROCEDURE IF EXISTS sp_constraint_tests;

DELIMITER $$

CREATE PROCEDURE sp_constraint_tests ()
BEGIN
    DECLARE v_failed  INT DEFAULT 0;
    DECLARE v_outcome VARCHAR(10);
    DECLARE v_c       INT;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_failed = 1;

    SELECT country_id INTO v_c FROM country WHERE country_name = 'India';
    START TRANSACTION;

    -- PRIMARY KEY / UNIQUE -----------------------------------------------
    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2025, 12, 1, 8);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'PK: duplicate arrival_record key' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO country (country_id, country_name, region_id) VALUES (1, 'Newland', 18);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'PK: duplicate country_id' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO country (country_id, country_name, region_id) VALUES (900, 'India', 18);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'UNIQUE: duplicate country_name' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO data_source (source_id, source_name, publisher, coverage_year, months_covered, coverage, retrieved_date)
    VALUES (90, 'Other 2025', 'X', 2025, 12, 'FULL_YEAR', '2026-10-14');
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'UNIQUE: second data source for the same year' AS test, v_outcome AS outcome, 'REJECTED' AS expected;


    -- NOT NULL -----------------------------------------------------------
    SET v_failed = 0;
    INSERT INTO country (country_id, country_name, region_id) VALUES (901, NULL, 18);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'NOT NULL: country without a name' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2026, 4, NULL, 9);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'NOT NULL: arrivals missing' AS test, v_outcome AS outcome, 'REJECTED' AS expected;


    -- FOREIGN KEY --------------------------------------------------------
    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (9999, 2026, 4, 5, 9);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'FK: record for an unknown country' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2025, 14, 5, 8);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'FK: record for an unknown month (14)' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2026, 4, 5, 99);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'FK: record from an unknown data source' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO country (country_id, country_name, region_id) VALUES (902, 'Nowhere', 999);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'FK: country in an unknown region' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    DELETE FROM region WHERE region_id = 18;
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'FK RESTRICT: delete a region that still has countries' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    DELETE FROM data_source WHERE source_id = 8;
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'FK RESTRICT: delete a data source that still has records' AS test, v_outcome AS outcome, 'REJECTED' AS expected;


    -- CHECK --------------------------------------------------------------
    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2026, 4, -1, 9);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'CHECK: negative arrivals' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO month_ref (month_no, month_name, quarter_no, days_in_month, monsoon)
    VALUES (13, 'Smarch', 4, 30, 'NORTH-EAST');
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'CHECK: month number 13 in month_ref' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    UPDATE month_ref SET monsoon = 'DRY' WHERE month_no = 1;
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'CHECK: invalid monsoon value' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO region (region_id, region_name, region_level, parent_region_id)
    VALUES (950, 'Atlantis', 'CONTINENT', 1);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'CHECK: continent with a parent region' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO data_source (source_id, source_name, publisher, coverage_year, months_covered, coverage, retrieved_date)
    VALUES (91, 'Half 2030', 'X', 2030, 6, 'FULL_YEAR', '2026-10-14');
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'CHECK: FULL_YEAR source with 6 months' AS test, v_outcome AS outcome, 'REJECTED' AS expected;


    -- TRIGGERS -----------------------------------------------------------
    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2099, 12, 5, 9);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'TRIGGER: month in the future' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2025, 1, 5, 9);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'TRIGGER: year does not match the data source' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    UPDATE arrival_record SET record_month = 1
    WHERE country_id = v_c AND record_year = 2025 AND record_month = 12;
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'TRIGGER: change the key of a record' AS test, v_outcome AS outcome, 'REJECTED' AS expected;

    SET v_failed = 0;
    UPDATE arrival_record SET source_id = 1
    WHERE country_id = v_c AND record_year = 2025 AND record_month = 12;
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'TRIGGER: move a record to the workbook of another year' AS test, v_outcome AS outcome, 'REJECTED' AS expected;


    -- VALID DATA IS ACCEPTED ---------------------------------------------
    SET v_failed = 0;
    UPDATE arrival_record SET arrivals = arrivals + 1
    WHERE country_id = v_c AND record_year = 2025 AND record_month = 12;
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'VALID: correct a figure' AS test, v_outcome AS outcome, 'ACCEPTED' AS expected;

    SET v_failed = 0;
    INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
    VALUES (v_c, 2026, 4, 1234, 9);
    SET v_outcome = 'ACCEPTED';
    IF v_failed = 1 THEN
        SET v_outcome = 'REJECTED';
    END IF;
    SELECT 'VALID: new month for an existing country' AS test, v_outcome AS outcome, 'ACCEPTED' AS expected;

    ROLLBACK;
    SELECT COUNT(*) AS arrival_rows_after_tests FROM arrival_record;   -- 700: nothing was kept
END$$

DELIMITER ;

CALL sp_constraint_tests();
DROP PROCEDURE sp_constraint_tests;
SELECT 'Constraints.sql finished' AS status;
