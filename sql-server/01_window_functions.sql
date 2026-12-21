/* =====================================================================
   LESSON 01 - WINDOW FUNCTIONS
   =====================================================================

   NOTES
   -----
   What it is: a function that calculates over a set of rows (the
   "window") and returns one result PER ROW. Unlike GROUP BY, it does
   not collapse the rows into one.

   General form:
       FUNCTION() OVER (PARTITION BY group ORDER BY order)

   * OVER          : says it is a window function.
   * PARTITION BY  : splits the rows into groups (optional). Without it,
                     the window is the whole result.
   * ORDER BY      : the order inside each group.

   Functions in this lesson
   * LAG(col)        value from the PREVIOUS row -> change vs. last year
   * LEAD(col)       value from the NEXT row
   * ROW_NUMBER()    1, 2, 3, 4  (never repeats) -> "latest row per group"
   * RANK()          1, 1, 3     (ties repeat, next number is skipped)
   * DENSE_RANK()    1, 1, 2     (ties repeat, nothing is skipped)
   * AVG() OVER (... ROWS BETWEEN 11 PRECEDING AND CURRENT ROW)
                     12-row moving average

   Important rules
   * A window function cannot go in the WHERE. Calculate it in a CTE
     (WITH) and filter in the next SELECT. (Snowflake has QUALIFY;
     SQL Server does not.)
   * ROW_NUMBER picks one row at random when there is a tie: add a
     tie-breaker to the ORDER BY, or use RANK to see every tied row.
   * TOP goes in the final SELECT, always with ORDER BY.

   Interview phrases
   * "A window function calculates over a set of rows but keeps every row."
   * "I use LAG to compare each year with the previous one."
   * "I use ROW_NUMBER with PARTITION BY to get the latest row per group."
   ===================================================================== */

USE bpstat;
GO

/* ---------------------------------------------------------------------
   EXAMPLE 1 - LAG: GDP growth vs. the previous year
   Expected in the first row: 2025 | 308538.23 | 5.97
   --------------------------------------------------------------------- */
WITH pib AS (
    SELECT d.ano, f.valor,
           LAG(f.valor) OVER (ORDER BY d.ano) AS ano_anterior
    FROM gold.fact_observacao f
    JOIN gold.dim_serie s ON s.serie_key = f.serie_key
    JOIN gold.dim_data  d ON d.data_key  = f.data_key
    WHERE s.nome_curto = N'PIB a preços correntes'
)
SELECT ano, valor,
       ROUND(100 * (valor / ano_anterior - 1), 2) AS crescimento_pct
FROM pib
WHERE ano_anterior IS NOT NULL
ORDER BY ano DESC;

/* ---------------------------------------------------------------------
   EXAMPLE 2 - ROW_NUMBER: the latest value of each series
   Expected: PIB 2025-12-31 308538.234 | Taxa 2026-10-31 2.01
   --------------------------------------------------------------------- */
WITH ordenado AS (
    SELECT s.nome_curto, d.data, f.valor,
           ROW_NUMBER() OVER (
               PARTITION BY s.nome_curto
               ORDER BY d.data DESC
           ) AS rn
    FROM gold.fact_observacao f
    JOIN gold.dim_serie s ON s.serie_key = f.serie_key
    JOIN gold.dim_data  d ON d.data_key  = f.data_key
)
SELECT nome_curto, data, valor
FROM ordenado
WHERE rn = 1;

/* ---------------------------------------------------------------------
   EXAMPLE 3 - ROW_NUMBER vs RANK vs DENSE_RANK side by side
   Look at the ties in the rounded deposit rate values.
   --------------------------------------------------------------------- */
WITH taxa AS (
    SELECT d.data, ROUND(f.valor, 1) AS valor
    FROM gold.fact_observacao f
    JOIN gold.dim_serie s ON s.serie_key = f.serie_key
    JOIN gold.dim_data  d ON d.data_key  = f.data_key
    WHERE s.nome_curto = N'Taxa de novos depósitos até 1 ano'
)
SELECT TOP (10) data, valor,
       ROW_NUMBER() OVER (ORDER BY valor DESC) AS row_number_,
       RANK()       OVER (ORDER BY valor DESC) AS rank_,
       DENSE_RANK() OVER (ORDER BY valor DESC) AS dense_rank_
FROM taxa
ORDER BY valor DESC;


/* =====================================================================
   EXERCISES (try first without looking at the solutions)
   =====================================================================
   1. The 3 years with the highest GDP growth.                  [done]
      Expected: 1980 30.49 | 1977 28.93 | 1983 27.11

   2. The HIGHEST value of each series, with its date.          [done]
      Expected: PIB 2025 308538.234 | Taxa 2008 4.66

   3. Deposit rate: for each month, show the previous month's value
      and the difference (value - previous month). Use LAG.

   4. Deposit rate: 12-month moving average.
      Hint: AVG(f.valor) OVER (ORDER BY d.data
                               ROWS BETWEEN 11 PRECEDING AND CURRENT ROW)

   5. GDP: the year with the HIGHEST growth in each decade.
      Hint: decade = (year / 10) * 10 ; PARTITION BY decade.
   ===================================================================== */


/* =====================================================================
   SOLUTIONS
   ===================================================================== */

-- Solution 1: TOP in the final SELECT, ordered by growth
WITH pib AS (
    SELECT d.ano, f.valor,
           LAG(f.valor) OVER (ORDER BY d.ano) AS ano_anterior
    FROM gold.fact_observacao f
    JOIN gold.dim_serie s ON s.serie_key = f.serie_key
    JOIN gold.dim_data  d ON d.data_key  = f.data_key
    WHERE s.nome_curto = N'PIB a preços correntes'
)
SELECT TOP (3) ano, valor,
       ROUND(100 * (valor / ano_anterior - 1), 2) AS crescimento_pct
FROM pib
WHERE ano_anterior IS NOT NULL
ORDER BY crescimento_pct DESC;

-- Solution 2: RANK (shows every tied row, if any)
WITH ordenado AS (
    SELECT s.nome_curto, d.data, f.valor,
           RANK() OVER (PARTITION BY s.nome_curto ORDER BY f.valor DESC) AS rn
    FROM gold.fact_observacao f
    JOIN gold.dim_serie s ON s.serie_key = f.serie_key
    JOIN gold.dim_data  d ON d.data_key  = f.data_key
)
SELECT nome_curto, data, valor
FROM ordenado
WHERE rn = 1;

-- Solution 3
SELECT d.data, f.valor,
       LAG(f.valor) OVER (ORDER BY d.data)           AS mes_anterior,
       f.valor - LAG(f.valor) OVER (ORDER BY d.data) AS diferenca
FROM gold.fact_observacao f
JOIN gold.dim_serie s ON s.serie_key = f.serie_key
JOIN gold.dim_data  d ON d.data_key  = f.data_key
WHERE s.nome_curto = N'Taxa de novos depósitos até 1 ano'
ORDER BY d.data DESC;

-- Solution 4
SELECT d.data, f.valor,
       ROUND(AVG(f.valor) OVER (
           ORDER BY d.data
           ROWS BETWEEN 11 PRECEDING AND CURRENT ROW
       ), 3) AS media_12m
FROM gold.fact_observacao f
JOIN gold.dim_serie s ON s.serie_key = f.serie_key
JOIN gold.dim_data  d ON d.data_key  = f.data_key
WHERE s.nome_curto = N'Taxa de novos depósitos até 1 ano'
ORDER BY d.data DESC;

-- Solution 5: chained CTEs (first the growth, then the ranking)
WITH pib AS (
    SELECT d.ano, f.valor,
           LAG(f.valor) OVER (ORDER BY d.ano) AS ano_anterior
    FROM gold.fact_observacao f
    JOIN gold.dim_serie s ON s.serie_key = f.serie_key
    JOIN gold.dim_data  d ON d.data_key  = f.data_key
    WHERE s.nome_curto = N'PIB a preços correntes'
),
crescimento AS (
    SELECT ano, (ano / 10) * 10 AS decada,
           ROUND(100 * (valor / ano_anterior - 1), 2) AS crescimento_pct
    FROM pib
    WHERE ano_anterior IS NOT NULL
),
ranking AS (
    SELECT *, RANK() OVER (PARTITION BY decada ORDER BY crescimento_pct DESC) AS rn
    FROM crescimento
)
SELECT decada, ano, crescimento_pct
FROM ranking
WHERE rn = 1
ORDER BY decada;
