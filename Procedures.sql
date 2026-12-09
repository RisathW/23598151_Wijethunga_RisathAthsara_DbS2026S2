-- Procedures.sql: Stored procedures: sp_country_summary, sp_top_markets, sp_add_arrival, sp_month_report.
-- Run: sudo mysql, then  SOURCE Procedures.sql;  (sp_top_markets also needs Views.sql)
USE Wijethunga_23598151;

DROP PROCEDURE IF EXISTS sp_country_summary;
DROP PROCEDURE IF EXISTS sp_top_markets;
DROP PROCEDURE IF EXISTS sp_add_arrival;
DROP PROCEDURE IF EXISTS sp_month_report;

DELIMITER $$

-- sp_country_summary(country name, first year, last year): one row per year with arrivals, previous year's
-- arrivals and growth %.
CREATE PROCEDURE sp_country_summary (
    IN p_country_name VARCHAR(100),
    IN p_from_year    SMALLINT,
    IN p_to_year      SMALLINT
)
BEGIN
    DECLARE v_id INT DEFAULT NULL;

    SELECT country_id INTO v_id FROM country WHERE country_name = p_country_name;

    IF v_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'sp_country_summary: unknown country name';
    ELSEIF p_from_year > p_to_year THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'sp_country_summary: from_year must not exceed to_year';
    END IF;

    SELECT cur.record_year,
           COUNT(*)           AS months_reported,
           SUM(cur.arrivals)  AS total_arrivals,
           (SELECT SUM(p.arrivals) FROM arrival_record p
            WHERE  p.country_id = cur.country_id AND p.record_year = cur.record_year - 1)
                              AS prev_year_arrivals,
           ROUND(100 * (SUM(cur.arrivals) -
                        (SELECT SUM(p.arrivals) FROM arrival_record p
                         WHERE  p.country_id = cur.country_id AND p.record_year = cur.record_year - 1))
                 / (SELECT SUM(p.arrivals) FROM arrival_record p
                    WHERE  p.country_id = cur.country_id AND p.record_year = cur.record_year - 1), 1)
                              AS growth_pct
    FROM   arrival_record cur
    WHERE  cur.country_id = v_id
      AND  cur.record_year BETWEEN p_from_year AND p_to_year
    GROUP  BY cur.country_id, cur.record_year
    ORDER  BY cur.record_year;
END$$

-- sp_top_markets(year, n, OUT total): the n largest source markets of a year; the OUT parameter returns
-- the total of all markets (ties can add extra rows).
CREATE PROCEDURE sp_top_markets (
    IN  p_year           SMALLINT,
    IN  p_n              INT,
    OUT p_year_total     BIGINT
)
BEGIN
    SELECT SUM(arrivals) INTO p_year_total FROM arrival_record WHERE record_year = p_year;
    IF p_year_total IS NULL THEN
        SET p_year_total = 0;
    END IF;

    SELECT t.country_name,
           t.subregion,
           t.total_arrivals AS arrivals,
           ROUND(100 * t.total_arrivals / p_year_total, 2) AS pct_of_total
    FROM   v_country_year_total t
    WHERE  t.record_year = p_year
      AND  (SELECT COUNT(*) FROM v_country_year_total u
            WHERE  u.record_year = t.record_year AND u.total_arrivals > t.total_arrivals) < p_n
    ORDER  BY t.total_arrivals DESC;
END$$

-- sp_add_arrival(country, year, month, arrivals, OUT message): checks every rule with IF / ELSEIF, then
-- inserts one record in a transaction and returns a message.
CREATE PROCEDURE sp_add_arrival (
    IN  p_country_name VARCHAR(100),
    IN  p_year         SMALLINT,
    IN  p_month        INT,
    IN  p_arrivals     INT,
    OUT p_message      VARCHAR(200)
)
BEGIN
    DECLARE v_id     INT DEFAULT NULL;
    DECLARE v_source INT DEFAULT NULL;

    SELECT country_id INTO v_id FROM country WHERE country_name = p_country_name;
    SELECT source_id  INTO v_source FROM data_source WHERE coverage_year = p_year;

    IF v_id IS NULL THEN
        SET p_message = CONCAT('FAILED: country "', p_country_name, '" not found');
    ELSEIF v_source IS NULL THEN
        SET p_message = CONCAT('FAILED: no data source registered for year ', p_year);
    ELSEIF p_month < 1 OR p_month > 12 THEN
        SET p_message = 'FAILED: month must be between 1 and 12';
    ELSEIF p_year * 100 + p_month > DATE_FORMAT(CURDATE(), '%Y%m') THEN
        SET p_message = 'FAILED: the month has not happened yet (future period)';
    ELSEIF p_arrivals < 0 THEN
        SET p_message = 'FAILED: arrivals must not be negative';
    ELSEIF EXISTS (SELECT country_id FROM arrival_record
                   WHERE country_id = v_id AND record_year = p_year AND record_month = p_month) THEN
        SET p_message = 'FAILED: a value for this country, year and month already exists';
    ELSE
        START TRANSACTION;
            INSERT INTO arrival_record (country_id, record_year, record_month, arrivals, source_id)
            VALUES (v_id, p_year, p_month, p_arrivals, v_source);
        COMMIT;
        SET p_message = 'OK: record added';
    END IF;
END$$

-- sp_month_report(year): walks through the 12 months with a CURSOR and a LOOP, keeps a running total
-- in a user variable and reports the busiest month.
CREATE PROCEDURE sp_month_report (IN p_year SMALLINT)
BEGIN
    DECLARE v_done      INT DEFAULT 0;
    DECLARE v_month     INT;
    DECLARE v_name      VARCHAR(10);
    DECLARE v_arrivals  BIGINT;
    DECLARE v_months    INT DEFAULT 0;
    DECLARE v_peak_name VARCHAR(10) DEFAULT 'none';
    DECLARE v_peak      BIGINT DEFAULT 0;

    DECLARE cur_months CURSOR FOR
        SELECT month_no, month_name FROM month_ref ORDER BY month_no;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET @running_total = 0;

    OPEN cur_months;
    month_loop: LOOP
        FETCH cur_months INTO v_month, v_name;
        IF v_done = 1 THEN
            LEAVE month_loop;
        END IF;

        SELECT SUM(arrivals) INTO v_arrivals
        FROM   arrival_record
        WHERE  record_year = p_year AND record_month = v_month;
        IF v_arrivals IS NULL THEN
            SET v_arrivals = 0;
        END IF;

        SET @running_total = @running_total + v_arrivals;
        IF v_arrivals > 0 THEN
            SET v_months = v_months + 1;
        END IF;
        IF v_arrivals > v_peak THEN
            SET v_peak = v_arrivals;
            SET v_peak_name = v_name;
        END IF;
    END LOOP month_loop;
    CLOSE cur_months;

    SELECT p_year           AS record_year,
           v_months         AS months_with_data,
           @running_total   AS total_arrivals,
           v_peak_name      AS busiest_month,
           v_peak           AS busiest_month_arrivals;
END$$

DELIMITER ;
