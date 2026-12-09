-- Tables.sql: Creates the database Wijethunga_23598151 and all tables, keys and constraints (MySQL 8.0.16+).
-- Run: sudo mysql, then  SOURCE Tables.sql;

DROP DATABASE IF EXISTS Wijethunga_23598151;
CREATE DATABASE Wijethunga_23598151;
USE Wijethunga_23598151;

-- REGION : a continent or a UN M49 sub-region (e.g. "Southern Asia").
CREATE TABLE region (
    region_id         INT          NOT NULL,
    region_name       VARCHAR(50)  NOT NULL,
    region_level      VARCHAR(10)  NOT NULL,
    parent_region_id  INT          NULL,
    CONSTRAINT pk_region        PRIMARY KEY (region_id),
    CONSTRAINT uq_region_name   UNIQUE (region_name),
    -- no CASCADE here: MySQL does not allow a CHECK on a column that has a referential action
    CONSTRAINT fk_region_parent FOREIGN KEY (parent_region_id) REFERENCES region (region_id)
        ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT ck_region_level  CHECK ((region_level = 'CONTINENT' AND parent_region_id IS NULL)
                                    OR (region_level = 'SUBREGION' AND parent_region_id IS NOT NULL))
);

-- COUNTRY : a country / territory of residence of the visitors (the "market").
CREATE TABLE country (
    country_id    INT           NOT NULL,
    country_name  VARCHAR(100)  NOT NULL,
    region_id     INT           NOT NULL,
    CONSTRAINT pk_country        PRIMARY KEY (country_id),
    CONSTRAINT uq_country_name   UNIQUE (country_name),
    CONSTRAINT fk_country_region FOREIGN KEY (region_id) REFERENCES region (region_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- BLOC : an inter-governmental group (SAARC, ASEAN, EU ...).
-- Relationship MEMBER_OF : COUNTRY M ---- N BLOC  (mapped to table country_bloc).
CREATE TABLE bloc (
    bloc_id    INT          NOT NULL,
    bloc_code  VARCHAR(20)  NOT NULL,
    bloc_name  VARCHAR(120) NOT NULL,
    bloc_type  VARCHAR(30)  NOT NULL,
    CONSTRAINT pk_bloc       PRIMARY KEY (bloc_id),
    CONSTRAINT uq_bloc_code  UNIQUE (bloc_code)
);

CREATE TABLE country_bloc (
    country_id  INT NOT NULL,
    bloc_id     INT NOT NULL,
    CONSTRAINT pk_country_bloc PRIMARY KEY (country_id, bloc_id),
    CONSTRAINT fk_cb_country   FOREIGN KEY (country_id) REFERENCES country (country_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_cb_bloc      FOREIGN KEY (bloc_id)    REFERENCES bloc (bloc_id)
        ON UPDATE CASCADE ON DELETE CASCADE
);

-- MONTH_REF : the twelve months with quarter, days and monsoon season (North-East Dec-Feb, South-West May-Sep).
CREATE TABLE month_ref (
    month_no       INT          NOT NULL,
    month_name     VARCHAR(10)  NOT NULL,
    quarter_no     INT          NOT NULL,
    days_in_month  INT          NOT NULL,
    monsoon        VARCHAR(13)  NOT NULL,
    CONSTRAINT pk_month_ref   PRIMARY KEY (month_no),
    CONSTRAINT uq_month_name  UNIQUE (month_name),
    CONSTRAINT ck_month_no    CHECK (month_no BETWEEN 1 AND 12),
    CONSTRAINT ck_month_qtr   CHECK (quarter_no BETWEEN 1 AND 4),
    CONSTRAINT ck_month_days  CHECK (days_in_month BETWEEN 28 AND 31),
    CONSTRAINT ck_month_mon   CHECK (monsoon IN ('NORTH-EAST', 'SOUTH-WEST', 'INTER-MONSOON'))
);

-- DATA_SOURCE : the SLTDA workbook (one per year) a measurement was taken from.
-- Relationship RECORDED_IN : DATA_SOURCE 1 ---- N ARRIVAL_RECORD.
CREATE TABLE data_source (
    source_id       INT           NOT NULL,
    source_name     VARCHAR(150)  NOT NULL,
    publisher       VARCHAR(100)  NOT NULL,
    source_url      VARCHAR(255)  NULL,
    file_name       VARCHAR(255)  NULL,
    coverage_year   SMALLINT      NOT NULL,
    months_covered  INT           NOT NULL,
    coverage        VARCHAR(9)    NOT NULL,
    retrieved_date  DATE          NOT NULL,
    CONSTRAINT pk_data_source   PRIMARY KEY (source_id),
    CONSTRAINT uq_source_name   UNIQUE (source_name),
    CONSTRAINT uq_source_year   UNIQUE (coverage_year),
    CONSTRAINT ck_source_year   CHECK (coverage_year BETWEEN 2000 AND 2099),
    CONSTRAINT ck_source_months CHECK (months_covered BETWEEN 1 AND 12),
    CONSTRAINT ck_source_cov    CHECK ((coverage = 'FULL_YEAR' AND months_covered = 12)
                                    OR (coverage = 'PART_YEAR' AND months_covered < 12))
);

-- ARRIVAL_RECORD : WEAK ENTITY. A figure only exists for one country of residence in one month of one year,
-- so its primary key is the owner's key plus the partial key (record_year, record_month).
CREATE TABLE arrival_record (
    country_id    INT           NOT NULL,
    record_year   SMALLINT      NOT NULL,
    record_month  INT           NOT NULL,
    arrivals      INT           NOT NULL,
    source_id     INT           NOT NULL,
    note          VARCHAR(300)  NULL,
    CONSTRAINT pk_arrival_record PRIMARY KEY (country_id, record_year, record_month),
    CONSTRAINT fk_arrival_country FOREIGN KEY (country_id)   REFERENCES country (country_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_arrival_month   FOREIGN KEY (record_month) REFERENCES month_ref (month_no)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_arrival_source  FOREIGN KEY (source_id)    REFERENCES data_source (source_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_arrival_year    CHECK (record_year BETWEEN 2000 AND 2099),
    CONSTRAINT ck_arrival_value   CHECK (arrivals >= 0)
);

-- ARRIVAL_AUDIT : supporting table filled by the triggers in Triggers.sql.
CREATE TABLE arrival_audit (
    audit_id      INT          NOT NULL,
    action_type   VARCHAR(6)   NOT NULL,
    country_id    INT          NOT NULL,
    record_year   SMALLINT     NOT NULL,
    record_month  INT          NOT NULL,
    old_value     INT          NULL,
    new_value     INT          NULL,
    changed_at    DATETIME     NOT NULL,
    CONSTRAINT pk_arrival_audit PRIMARY KEY (audit_id),
    CONSTRAINT ck_audit_action  CHECK (action_type IN ('UPDATE', 'DELETE'))
);
