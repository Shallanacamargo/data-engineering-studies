/* =====================================================================
   LESSON 00 - SETUP: database, star schema and data load
   =====================================================================

   NOTES
   -----
   * Database: bpstat. Schema: gold (the project's Gold layer).
   * Star schema (Kimball):
       - gold.fact_observacao : the numbers (one value per series and date)
       - gold.dim_serie       : the WHAT (series name, unit, source...)
       - gold.dim_data        : the WHEN (year, quarter, month...)
   * Grain of the fact table: one row per series and date.
   * PRIMARY KEY  : the same key cannot appear twice.
   * REFERENCES   : foreign key; the fact table only accepts series and
                    dates that exist in the dimensions.
   * GO           : splits the script into batches. Needed because
                    CREATE SCHEMA and CREATE PROCEDURE must start a batch.
   * Staging      : the CSV goes into a temporary table (#stg_fact) first,
                    and only then into the final table, already converted.
   * dim_data is built from the date key 20251231 (yyyymmdd format),
     so it needs no file of its own.

   Expected at the end: series = 2, dates = 336, facts = 359.
   ===================================================================== */

-- 1. Database (run only once)
-- CREATE DATABASE bpstat;
-- GO

USE bpstat;
GO

-- 2. Schema and tables (safe to run again: only creates what is missing)
IF SCHEMA_ID('gold') IS NULL
    EXEC('CREATE SCHEMA gold');
GO

IF OBJECT_ID('gold.dim_serie') IS NULL
CREATE TABLE gold.dim_serie (
    serie_key          INT           NOT NULL PRIMARY KEY,
    descricao_completa NVARCHAR(500) NOT NULL,
    nome_curto         NVARCHAR(100) NOT NULL,
    fonte              NVARCHAR(200) NULL,
    metrica            NVARCHAR(200) NULL,
    periodicidade      NVARCHAR(50)  NULL,
    territorio         NVARCHAR(100) NULL,
    unidade_medida     NVARCHAR(100) NULL
);

IF OBJECT_ID('gold.dim_data') IS NULL
CREATE TABLE gold.dim_data (
    data_key  INT         NOT NULL PRIMARY KEY,
    data      DATE        NOT NULL,
    ano       INT         NOT NULL,
    trimestre INT         NOT NULL,
    mes       INT         NOT NULL,
    ano_mes   NVARCHAR(7) NOT NULL
);

IF OBJECT_ID('gold.fact_observacao') IS NULL
CREATE TABLE gold.fact_observacao (
    serie_key INT   NOT NULL REFERENCES gold.dim_serie (serie_key),
    data_key  INT   NOT NULL REFERENCES gold.dim_data (data_key),
    valor     FLOAT NULL,
    PRIMARY KEY (serie_key, data_key)
);
GO

-- 3. Load (can run many times: it clears and loads again)
DELETE FROM gold.fact_observacao;
DELETE FROM gold.dim_data;
DELETE FROM gold.dim_serie;

BULK INSERT gold.dim_serie
FROM 'C:\Users\PrimeIt\Documents\bpstat-data-platform\data\gold\dim_serie.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a');

-- Removes the \r (Windows line ending) left in the last column
UPDATE gold.dim_serie
SET unidade_medida = REPLACE(unidade_medida, CHAR(13), '');

DROP TABLE IF EXISTS #stg_fact;
CREATE TABLE #stg_fact (serie_key INT, data_key INT, valor VARCHAR(50));

BULK INSERT #stg_fact
FROM 'C:\Users\PrimeIt\Documents\bpstat-data-platform\data\gold\fact_observacao.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a');

-- dim_data from the key: CONVERT style 112 reads 'yyyymmdd'
INSERT INTO gold.dim_data (data_key, data, ano, trimestre, mes, ano_mes)
SELECT k.data_key, x.d, YEAR(x.d), DATEPART(QUARTER, x.d), MONTH(x.d),
       CONVERT(CHAR(7), x.d, 126)
FROM (SELECT DISTINCT data_key FROM #stg_fact) AS k
CROSS APPLY (SELECT CONVERT(DATE, CONVERT(CHAR(8), k.data_key), 112) AS d) AS x;

-- NULLIF turns empty text into NULL before converting to a number
INSERT INTO gold.fact_observacao (serie_key, data_key, valor)
SELECT serie_key, data_key,
       CONVERT(FLOAT, NULLIF(REPLACE(valor, CHAR(13), ''), ''))
FROM #stg_fact;

-- 4. Check
SELECT
    (SELECT COUNT(*) FROM gold.dim_serie)       AS series,  -- 2
    (SELECT COUNT(*) FROM gold.dim_data)        AS dates,   -- 336
    (SELECT COUNT(*) FROM gold.fact_observacao) AS facts;   -- 359
