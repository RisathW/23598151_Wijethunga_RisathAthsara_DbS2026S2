-- Transactions.sql: Shows COMMIT, ROLLBACK, a trigger inside a transaction and an atomic procedure.
-- Run: sudo mysql, then  SOURCE Transactions.sql;
USE Wijethunga_23598151;

SET @in = (SELECT country_id FROM country WHERE country_name = 'India');
SET @cn = (SELECT country_id FROM country WHERE country_name = 'China');

SELECT '--- 0. autocommit is on by default: one statement = one transaction' AS demo;
SELECT @@autocommit AS autocommit_is_on;

-- Start state: India, December 2025
SELECT country_id, record_year, record_month, arrivals FROM arrival_record
WHERE  country_id = @in AND record_year = 2025 AND record_month = 12;
SELECT COUNT(*) AS audit_rows_at_start FROM arrival_audit;

-- 1. COMMIT : a correction and its audit row become permanent together
SELECT '--- 1. COMMIT' AS demo;
START TRANSACTION;
    UPDATE arrival_record SET arrivals = arrivals + 100
    WHERE  country_id = @in AND record_year = 2025 AND record_month = 12;
    -- inside the transaction we already see our own change and the trigger's audit row
    SELECT arrivals AS india_dec_2025_inside_tx FROM arrival_record
    WHERE  country_id = @in AND record_year = 2025 AND record_month = 12;
    SELECT COUNT(*) AS audit_rows_inside_tx FROM arrival_audit;
COMMIT;
SELECT COUNT(*) AS audit_rows_after_commit FROM arrival_audit;   -- one more, permanent

-- 2. ROLLBACK : the change AND the trigger's audit row vanish together (Atomicity)
SELECT '--- 2. ROLLBACK' AS demo;
START TRANSACTION;
    UPDATE arrival_record SET arrivals = 0
    WHERE  country_id = @in AND record_year = 2025 AND record_month = 12;
    SELECT COUNT(*) AS audit_rows_inside_tx FROM arrival_audit;
ROLLBACK;
SELECT arrivals AS india_dec_2025_after_rollback FROM arrival_record
WHERE  country_id = @in AND record_year = 2025 AND record_month = 12;   -- the value from step 1
SELECT COUNT(*) AS audit_rows_after_rollback FROM arrival_audit;        -- same as after step 1

-- 3. Trigger + transaction : a DELETE writes one audit row per deleted record; ROLLBACK
--    brings back the records and removes the audit rows
SELECT '--- 3. trigger inside a transaction' AS demo;
START TRANSACTION;
    DELETE FROM arrival_record WHERE country_id = @cn AND record_year = 2026;
    SELECT COUNT(*) AS audit_rows_inside_tx FROM arrival_audit WHERE country_id = @cn;
ROLLBACK;
SELECT COUNT(*) AS audit_rows_after_rollback FROM arrival_audit WHERE country_id = @cn;
SELECT COUNT(*) AS china_2026_rows_after_rollback FROM arrival_record
WHERE  country_id = @cn AND record_year = 2026;

-- 4. All-or-nothing unit of work : move a figure between two markets in one transaction
SELECT '--- 4. two-step correction in one transaction' AS demo;
DROP PROCEDURE IF EXISTS demo_move_arrivals;
DELIMITER $$
CREATE PROCEDURE demo_move_arrivals (
    IN  p_from INT, IN p_to INT, IN p_year SMALLINT, IN p_month INT, IN p_amount BIGINT,
    OUT p_message VARCHAR(200)
)
BEGIN
    DECLARE v_failed INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_failed = 1;

    START TRANSACTION;
        UPDATE arrival_record SET arrivals = arrivals - p_amount
        WHERE  country_id = p_from AND record_year = p_year AND record_month = p_month;
        IF v_failed = 0 THEN
            UPDATE arrival_record SET arrivals = arrivals + p_amount
            WHERE  country_id = p_to AND record_year = p_year AND record_month = p_month;
        END IF;

    IF v_failed = 0 THEN
        COMMIT;
        SET p_message = 'OK: both updates committed';
    ELSE
        ROLLBACK;
        SET p_message = 'FAILED: both updates rolled back';
    END IF;
END$$
DELIMITER ;

-- 4a. succeeds : 50 arrivals move from China to India
CALL demo_move_arrivals(@cn, @in, 2025, 6, 50, @msg);  SELECT @msg AS result;
SELECT country_id, arrivals FROM arrival_record
WHERE  country_id IN (@in, @cn) AND record_year = 2025 AND record_month = 6;

-- 4b. fails : the first update would make China's figure negative, so CHECK ck_arrival_value
--     rejects it and the procedure rolls back; nothing changes
CALL demo_move_arrivals(@cn, @in, 2025, 6, 999999999, @msg);  SELECT @msg AS result;
SELECT country_id, arrivals FROM arrival_record
WHERE  country_id IN (@in, @cn) AND record_year = 2025 AND record_month = 6;   -- same as 4a

-- restore the figures changed in steps 1 and 4 (committed, so logged in arrival_audit too)
CALL demo_move_arrivals(@in, @cn, 2025, 6, 50, @msg);
UPDATE arrival_record SET arrivals = arrivals - 100
WHERE  country_id = @in AND record_year = 2025 AND record_month = 12;
DROP PROCEDURE IF EXISTS demo_move_arrivals;

-- =====================================================================================
-- 5. Isolation (needs TWO terminals - the commands below are comments, run them by hand).
--    InnoDB uses REPEATABLE READ by default (lecture L10).
-- =====================================================================================
-- Session A:  START TRANSACTION;
--             UPDATE arrival_record SET arrivals = arrivals + 1
--             WHERE country_id = 10 AND record_year = 2025 AND record_month = 12;   -- row lock
-- Session B:  SELECT arrivals FROM arrival_record
--             WHERE country_id = 10 AND record_year = 2025 AND record_month = 12;
--                 -> sees the OLD value (no dirty read)
--             UPDATE arrival_record SET arrivals = 5
--             WHERE country_id = 10 AND record_year = 2025 AND record_month = 12;
--                 -> WAITS for A's lock (error 1205 after innodb_lock_wait_timeout)
-- Session A:  ROLLBACK;   -> B's update now proceeds

-- 6. Final check : the figures are back to the loaded values
SELECT '--- 5. final check' AS demo;
SELECT COUNT(*) AS arrival_rows FROM arrival_record;                       -- 700
SELECT country_id, record_month, arrivals FROM arrival_record
WHERE  country_id IN (@in, @cn) AND record_year = 2025 AND record_month IN (6, 12);
SELECT audit_id, action_type, country_id, record_year, record_month, old_value, new_value
FROM   arrival_audit ORDER BY audit_id;     -- only the committed changes were logged
SELECT 'Transactions.sql finished' AS demo;
