-- LoadData.sql: Loads the same data from the CSV files with LOAD DATA LOCAL INFILE (use instead of Values.sql).
-- Run: sudo mysql --local-infile=1, then  SOURCE Tables.sql;  SOURCE LoadData.sql;
USE Wijethunga_23598151;

-- region (27 rows) and data_source (9 rows): plain INSERT
INSERT INTO region (region_id, region_name, region_level, parent_region_id) VALUES
  (1, 'Africa', 'CONTINENT', NULL),
  (2, 'Americas', 'CONTINENT', NULL),
  (3, 'Asia', 'CONTINENT', NULL),
  (4, 'Europe', 'CONTINENT', NULL),
  (5, 'Oceania', 'CONTINENT', NULL),
  (6, 'Northern Africa', 'SUBREGION', 1),
  (7, 'Eastern Africa', 'SUBREGION', 1),
  (8, 'Middle Africa', 'SUBREGION', 1),
  (9, 'Southern Africa', 'SUBREGION', 1),
  (10, 'Western Africa', 'SUBREGION', 1),
  (11, 'Caribbean', 'SUBREGION', 2),
  (12, 'Central America', 'SUBREGION', 2),
  (13, 'South America', 'SUBREGION', 2),
  (14, 'Northern America', 'SUBREGION', 2),
  (15, 'Central Asia', 'SUBREGION', 3),
  (16, 'Eastern Asia', 'SUBREGION', 3),
  (17, 'South-eastern Asia', 'SUBREGION', 3),
  (18, 'Southern Asia', 'SUBREGION', 3),
  (19, 'Western Asia', 'SUBREGION', 3),
  (20, 'Northern Europe', 'SUBREGION', 4),
  (21, 'Southern Europe', 'SUBREGION', 4),
  (22, 'Western Europe', 'SUBREGION', 4),
  (23, 'Eastern Europe', 'SUBREGION', 4),
  (24, 'Australia and New Zealand', 'SUBREGION', 5),
  (25, 'Melanesia', 'SUBREGION', 5),
  (26, 'Micronesia', 'SUBREGION', 5),
  (27, 'Polynesia', 'SUBREGION', 5);

INSERT INTO data_source (source_id, source_name, publisher, source_url, file_name, coverage_year, months_covered, coverage, retrieved_date) VALUES
  (1, 'SLTDA Tourist Arrivals from All Countries - 2018', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', '1f57ba68a4949cbc2d4588b17429dfb7.xlsx', 2018, 12, 'FULL_YEAR', '2026-10-14'),
  (2, 'SLTDA Tourist Arrivals from All Countries - 2019', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', '914838f70eff587cef760526192b272b.xlsx', 2019, 12, 'FULL_YEAR', '2026-10-14'),
  (3, 'SLTDA Tourist Arrivals from All Countries - 2020', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', 'Tourist Arrivals - 20203945423401.xlsx', 2020, 12, 'FULL_YEAR', '2026-10-14'),
  (4, 'SLTDA Tourist Arrivals from All Countries - 2021', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', 'Tourist Arrival - January to December 2021549178717.xlsx', 2021, 12, 'FULL_YEAR', '2026-10-14'),
  (5, 'SLTDA Tourist Arrivals from All Countries - 2022', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', 'Tourist Arrivals All Countries - 2022(Jan - Dec)862066154.xlsx', 2022, 12, 'FULL_YEAR', '2026-10-14'),
  (6, 'SLTDA Tourist Arrivals from All Countries - 2023', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', 'All Countries 2023 ( Jan _ Dec).xlsx', 2023, 12, 'FULL_YEAR', '2026-10-14'),
  (7, 'SLTDA Tourist Arrivals from All Countries - 2024', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', 'All-Countries-2024-Jan-Dec.xlsx', 2024, 12, 'FULL_YEAR', '2026-10-14'),
  (8, 'SLTDA Tourist Arrivals from All Countries - 2025', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', 'All_Countries_Jan_ Dec_ 2025 Final.xlsx', 2025, 12, 'FULL_YEAR', '2026-10-14'),
  (9, 'SLTDA Tourist Arrivals from All Countries - 2026', 'Sri Lanka Tourism Development Authority', 'https://sltda.gov.lk/en/tourist-arrivals-from-all-countries', 'All_Countries_Jan-Sep _2026.xlsx', 2026, 9, 'PART_YEAR', '2026-10-14');

-- month_ref (12 rows)
LOAD DATA LOCAL INFILE 'data/month_ref.csv'
INTO TABLE month_ref
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(month_no, month_name, quarter_no, days_in_month, monsoon);

-- bloc (7 rows)
LOAD DATA LOCAL INFILE 'data/bloc.csv'
INTO TABLE bloc
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(bloc_id, bloc_code, bloc_name, bloc_type);

-- country (202 rows)
LOAD DATA LOCAL INFILE 'data/country.csv'
INTO TABLE country
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(country_id, country_name, region_id);

-- country_bloc (131 rows)
LOAD DATA LOCAL INFILE 'data/country_bloc.csv'
INTO TABLE country_bloc
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(country_id, bloc_id);

-- arrival_record (700 rows)
LOAD DATA LOCAL INFILE 'data/arrival_record.csv'
INTO TABLE arrival_record
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(country_id, record_year, record_month, arrivals, source_id);

-- check the row counts
SELECT "region" AS tbl, COUNT(*) AS n FROM region UNION SELECT "country", COUNT(*) FROM country
UNION SELECT "bloc", COUNT(*) FROM bloc UNION SELECT "country_bloc", COUNT(*) FROM country_bloc
UNION SELECT "month_ref", COUNT(*) FROM month_ref UNION SELECT "data_source", COUNT(*) FROM data_source
UNION SELECT "arrival_record", COUNT(*) FROM arrival_record;
