/* =====================================================================
   LESSON 03 - INCREMENTAL LOAD WITH MERGE
   =====================================================================

   NOTES
   -----
   Full load vs. incremental load
   * Full load       : delete everything and load it all again (what
                       00_setup.sql does). Simple, but slow with big tables.
   * Incremental load: only load what is NEW or CHANGED. This is what real
                       pipelines does every day.

   The problem: a new file arrives with some rows we already have
   (maybe with a corrected value) and some rows that are new.
   If we just INSERT, we get duplicates (or a primary key error).

   MERGE solves it in one statement ("upsert" = update + insert):

       MERGE target AS t
       USING source AS s
           ON t.key = s.key                         -- how rows match
       WHEN MATCHED AND t.value <> s.value THEN     -- exists, but changed
           UPDATE SET t.value = s.value
       WHEN NOT MATCHED BY TARGET THEN              -- new row
           INSERT (key, value) VALUES (s.key, s.value)
       WHEN NOT MATCHED BY SOURCE THEN              -- in target, not in file
           DELETE;                                  -- (optional, careful!)

   * The MERGE must end with a semicolon ;
   * OUTPUT $action shows what happened to each row: INSERT, UPDATE, DELETE.
   * The source must not have the same key twice, or MERGE fails.
     Remove duplicates first (ROW_NUMBER, lesson 01).
   * WITH (HOLDLOCK) on the target avoids problems when two loads run at
     the same time.
   * Idempotent: running the load twice gives the same result, with no
     duplicates. This is the property interviewers ask about.
   * Use WHEN NOT MATCHED BY SOURCE ... DELETE only when the file is the
     FULL truth. With a file that has only the latest months, it would
     delete all the history!
   * Null values: t.value <> s.value is not true when one side is NULL.
     To compare safely, use: ISNULL(t.value, -1) <> ISNULL(s.value, -1)
     or IS DISTINCT FROM (SQL Server 2022+).

   Interview phrases
   * "I use MERGE for incremental loads: it updates changed rows and
      inserts new ones."
   * "My loads are idempotent: if they run twice, there are no duplicates."
   * "I load into a staging table first, remove duplicates, then MERGE."
   ===================================================================== */

USE bpstat;
GO

/* ---------------------------------------------------------------------
   STEP 1 - A staging table: where the "new file" lands
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS gold.stg_observacao;

CREATE TABLE gold.stg_observacao (
    serie_key INT   NOT NULL,
    data_key  INT   NOT NULL,
    valor     FLOAT NULL
);

/* ---------------------------------------------------------------------
   STEP 2 - Simulate a new file for the deposit rate:
            * October 2026 again, with a CORRECTED value (2.01 -> 2.05)
            * November 2026, a NEW month
   --------------------------------------------------------------------- */
DECLARE @taxa INT = (
    SELECT serie_key FROM gold.dim_serie
    WHERE nome_curto = N'Taxa de novos depósitos até 1 ano'
);

INSERT INTO gold.stg_observacao (serie_key, data_key, valor)
VALUES (@taxa, 20261031, 2.05),
       (@taxa, 20261130, 1.98);

SELECT * FROM gold.stg_observacao;

/* ---------------------------------------------------------------------
   STEP 3 - The new date must exist in dim_data first (foreign key!)
   --------------------------------------------------------------------- */
INSERT INTO gold.dim_data (data_key, data, ano, trimestre, mes, ano_mes)
SELECT k.data_key, x.d, YEAR(x.d), DATEPART(QUARTER, x.d), MONTH(x.d),
       CONVERT(CHAR(7), x.d, 126)
FROM (SELECT DISTINCT data_key FROM gold.stg_observacao) AS k
CROSS APPLY (SELECT CONVERT(DATE, CONVERT(CHAR(8), k.data_key), 112) AS d) AS x
WHERE NOT EXISTS (SELECT 1 FROM gold.dim_data d WHERE d.data_key = k.data_key);

/* ---------------------------------------------------------------------
   STEP 4 - The MERGE
   Expected the 1st time: 1 UPDATE (October) and 1 INSERT (November).
   --------------------------------------------------------------------- */
MERGE gold.fact_observacao WITH (HOLDLOCK) AS t
USING gold.stg_observacao AS s
    ON  t.serie_key = s.serie_key
    AND t.data_key  = s.data_key
WHEN MATCHED AND ISNULL(t.valor, -1) <> ISNULL(s.valor, -1) THEN
    UPDATE SET t.valor = s.valor
WHEN NOT MATCHED BY TARGET THEN
    INSERT (serie_key, data_key, valor)
    VALUES (s.serie_key, s.data_key, s.valor)
OUTPUT $action AS acao, inserted.serie_key, inserted.data_key,
       deleted.valor AS valor_antigo, inserted.valor AS valor_novo;

/* ---------------------------------------------------------------------
   STEP 5 - Check: 360 facts now (359 + November)
   --------------------------------------------------------------------- */
SELECT COUNT(*) AS facts FROM gold.fact_observacao;   -- 360

SELECT TOP (3) d.data, f.valor
FROM gold.fact_observacao f
JOIN gold.dim_data d ON d.data_key = f.data_key
WHERE f.serie_key = (SELECT serie_key FROM gold.dim_serie
                     WHERE nome_curto = N'Taxa de novos depósitos até 1 ano')
ORDER BY d.data DESC;   -- 2026-11-30 1.98 | 2026-10-31 2.05 | ...


/* =====================================================================
   EXERCISES
   =====================================================================
   1. Run the MERGE from STEP 4 again (select it and press F5).
      What does OUTPUT show? How many facts are there now?
      (This proves the load is idempotent.)

   2. Wrap STEPS 3 and 4 in a stored procedure gold.usp_load_observacao,
      with SET NOCOUNT ON and BEGIN TRY / BEGIN CATCH.
      In the CATCH, use THROW; to send the error back.
      Test: EXEC gold.usp_load_observacao;

   3. Put a duplicate in staging (the same serie_key and data_key twice,
      with different values) and run the procedure. What error appears?
      Then fix the source of the MERGE so it keeps only one row per key.
      Hint: a CTE with ROW_NUMBER() OVER (PARTITION BY serie_key, data_key
            ORDER BY ...) and WHERE rn = 1.

   4. Reset the data back to the original 359 rows.
      Hint: run 00_setup.sql again.
   ===================================================================== */


/* =====================================================================
   SOLUTIONS
   ===================================================================== */

-- Solution 1: OUTPUT shows no rows, and there are still 360 facts.
-- Nothing changed in the file, so nothing changes in the table.

-- Solution 2 (already with the fix from exercise 3)
GO
CREATE OR ALTER PROCEDURE gold.usp_load_observacao
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        -- New dates first (foreign key)
        INSERT INTO gold.dim_data (data_key, data, ano, trimestre, mes, ano_mes)
        SELECT k.data_key, x.d, YEAR(x.d), DATEPART(QUARTER, x.d), MONTH(x.d),
               CONVERT(CHAR(7), x.d, 126)
        FROM (SELECT DISTINCT data_key FROM gold.stg_observacao) AS k
        CROSS APPLY (SELECT CONVERT(DATE, CONVERT(CHAR(8), k.data_key), 112) AS d) AS x
        WHERE NOT EXISTS (SELECT 1 FROM gold.dim_data d WHERE d.data_key = k.data_key);

        -- One row per key: the CTE removes duplicates before the MERGE
        WITH origem AS (
            SELECT serie_key, data_key, valor,
                   ROW_NUMBER() OVER (
                       PARTITION BY serie_key, data_key
                       ORDER BY valor DESC          -- rule to choose; in real life: the newest load
                   ) AS rn
            FROM gold.stg_observacao
        )
        MERGE gold.fact_observacao WITH (HOLDLOCK) AS t
        USING (SELECT serie_key, data_key, valor FROM origem WHERE rn = 1) AS s
            ON  t.serie_key = s.serie_key
            AND t.data_key  = s.data_key
        WHEN MATCHED AND ISNULL(t.valor, -1) <> ISNULL(s.valor, -1) THEN
            UPDATE SET t.valor = s.valor
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (serie_key, data_key, valor)
            VALUES (s.serie_key, s.data_key, s.valor)
        OUTPUT $action AS acao, inserted.data_key, inserted.valor;
    END TRY
    BEGIN CATCH
        THROW;   -- sends the original error back to whoever called it
    END CATCH
END;
GO

EXEC gold.usp_load_observacao;

-- Solution 3: the error without the CTE is
-- "The MERGE statement attempted to UPDATE or DELETE the same row more than once."
-- Test the duplicate:
INSERT INTO gold.stg_observacao (serie_key, data_key, valor)
SELECT serie_key, 20261130, 1.95
FROM gold.dim_serie WHERE nome_curto = N'Taxa de novos depósitos até 1 ano';

EXEC gold.usp_load_observacao;   -- works: keeps one row per key

-- Solution 4: open 00_setup.sql and run it (back to 2 | 336 | 359).
-- Then clean up the staging table:
DROP TABLE IF EXISTS gold.stg_observacao;

select * from gold.fact_observacao