-- Build.sql: Builds everything: tables, data, procedures, triggers, views, then checks the row counts.
-- Run: sudo mysql, then  SOURCE Build.sql;  (do not also run LoadData.sql)
SOURCE Tables.sql;
SOURCE Values.sql;
SOURCE Procedures.sql;
SOURCE Triggers.sql;
SOURCE Views.sql;

-- Final check : stop the build with an error if a table did not load completely
USE Wijethunga_23598151;
DROP PROCEDURE IF EXISTS sp_build_check;
DELIMITER $$
CREATE PROCEDURE sp_build_check ()
BEGIN
    DECLARE v_records INT;
    DECLARE v_countries INT;

    SELECT COUNT(*) INTO v_records   FROM arrival_record;
    SELECT COUNT(*) INTO v_countries FROM country;

    IF v_records <> 700 OR v_countries <> 202 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Build check failed: arrival_record should hold 700 rows and country 202';
    END IF;
END$$
DELIMITER ;
CALL sp_build_check();
DROP PROCEDURE sp_build_check;

SELECT 'Build finished - all tables loaded' AS status;
SELECT 'arrival_record' AS tbl, COUNT(*) AS n FROM arrival_record
UNION SELECT 'country', COUNT(*) FROM country
UNION SELECT 'region', COUNT(*) FROM region;
