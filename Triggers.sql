-- Triggers.sql: Triggers on arrival_record: BEFORE INSERT, BEFORE UPDATE, AFTER UPDATE, AFTER DELETE.
-- Run: sudo mysql, then  SOURCE Triggers.sql;
USE Wijethunga_23598151;

DROP TRIGGER IF EXISTS trg_arrival_bi;
DROP TRIGGER IF EXISTS trg_arrival_bu;
DROP TRIGGER IF EXISTS trg_arrival_au;
DROP TRIGGER IF EXISTS trg_arrival_ad;

DELIMITER $$

-- A new record may not lie in the future and must belong to the year its data source covers.
-- DATE_FORMAT(CURDATE(), '%Y%m') is the current year and month as one number (e.g. 202610).
CREATE TRIGGER trg_arrival_bi
BEFORE INSERT ON arrival_record
FOR EACH ROW
BEGIN
    DECLARE v_cov_year SMALLINT;

    IF NEW.record_year * 100 + NEW.record_month > DATE_FORMAT(CURDATE(), '%Y%m') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'arrival_record: the month has not happened yet (future period)';
    END IF;

    SELECT coverage_year INTO v_cov_year FROM data_source WHERE source_id = NEW.source_id;
    IF v_cov_year IS NOT NULL AND v_cov_year <> NEW.record_year THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'arrival_record: record_year does not match the year covered by the data source';
    END IF;
END$$

-- The key identifies the fact; a different country/month is a different row.
CREATE TRIGGER trg_arrival_bu
BEFORE UPDATE ON arrival_record
FOR EACH ROW
BEGIN
    DECLARE v_cov_year SMALLINT;

    IF NEW.record_year <> OLD.record_year
       OR NEW.record_month <> OLD.record_month
       OR NEW.country_id <> OLD.country_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'arrival_record: key columns cannot be changed - delete and re-insert instead';
    END IF;

    -- same year/source rule as trg_arrival_bi, so an UPDATE cannot re-point a record to a
    -- workbook of another year
    IF NEW.source_id <> OLD.source_id THEN
        SELECT coverage_year INTO v_cov_year FROM data_source WHERE source_id = NEW.source_id;
        IF v_cov_year IS NOT NULL AND v_cov_year <> NEW.record_year THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'arrival_record: record_year does not match the year covered by the data source';
        END IF;
    END IF;
END$$

-- Every correction of the number of arrivals is logged. The audit number is the highest
-- number so far plus one (1 for the first row).
CREATE TRIGGER trg_arrival_au
AFTER UPDATE ON arrival_record
FOR EACH ROW
BEGIN
    DECLARE v_last INT;

    IF OLD.arrivals <> NEW.arrivals THEN
        SELECT MAX(audit_id) INTO v_last FROM arrival_audit;
        IF v_last IS NULL THEN
            SET v_last = 0;
        END IF;
        INSERT INTO arrival_audit (audit_id, action_type, country_id, record_year, record_month,
                                   old_value, new_value, changed_at)
        VALUES (v_last + 1, 'UPDATE', OLD.country_id, OLD.record_year, OLD.record_month,
                OLD.arrivals, NEW.arrivals, SYSDATE());
    END IF;
END$$

-- A deleted record is kept in the audit table (new_value stays NULL).
CREATE TRIGGER trg_arrival_ad
AFTER DELETE ON arrival_record
FOR EACH ROW
BEGIN
    DECLARE v_last INT;

    SELECT MAX(audit_id) INTO v_last FROM arrival_audit;
    IF v_last IS NULL THEN
        SET v_last = 0;
    END IF;
    INSERT INTO arrival_audit (audit_id, action_type, country_id, record_year, record_month,
                               old_value, new_value, changed_at)
    VALUES (v_last + 1, 'DELETE', OLD.country_id, OLD.record_year, OLD.record_month,
            OLD.arrivals, NULL, SYSDATE());
END$$

DELIMITER ;

SHOW TRIGGERS;
