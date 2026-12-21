/* =====================================================================
   LESSON 02 - STORED PROCEDURES
   =====================================================================

   NOTES
   -----
   What it is: T-SQL code saved on the server, with a name, that can
   take parameters. You run it with EXEC.

   Why use them
   * Reuse: write once, call many times.
   * Security: grant permission to run the procedure, not to the tables.
   * Performance: SQL Server caches the execution plan.
   * Loads (ETL): this is where load logic lives, e.g. the MERGE in
     lesson 03.

   Parts
   * CREATE OR ALTER PROCEDURE schema.name : creates it, or changes it if
                                             it already exists.
   * @parameter TYPE                       : an input of the procedure.
   * @parameter TYPE = value               : a parameter with a default.
   * AS BEGIN ... END                       : the body.
   * SET NOCOUNT ON                         : hides "(n rows affected)";
                                              good practice in every one.
   * EXEC schema.name @parameter = value    : runs the procedure.
   * Prefix usp_ = user stored procedure (avoid sp_, reserved for system).

   Interview phrases
   * "A stored procedure is saved code I can run with parameters."
   * "In my last project, I wrote stored procedures to load data for the
      reports we submitted to Banco de Portugal."
   ===================================================================== */

USE bpstat;
GO

/* ---------------------------------------------------------------------
   EXAMPLE - highest value of a series, chosen by parameter
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE gold.usp_maximo_serie
    @nome_curto NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;

    WITH ordenado AS (
        SELECT s.nome_curto, d.data, f.valor,
               RANK() OVER (ORDER BY f.valor DESC) AS rn
        FROM gold.fact_observacao f
        JOIN gold.dim_serie s ON s.serie_key = f.serie_key
        JOIN gold.dim_data  d ON d.data_key  = f.data_key
        WHERE s.nome_curto = @nome_curto
    )
    SELECT nome_curto, data, valor
    FROM ordenado
    WHERE rn = 1;
END;
GO

-- Expected: PIB a preços correntes | 2025-12-31 | 308538.234
EXEC gold.usp_maximo_serie @nome_curto = N'PIB a preços correntes';
EXEC gold.usp_maximo_serie @nome_curto = N'Taxa de novos depósitos até 1 ano';


/* =====================================================================
   EXERCISES
   =====================================================================
   1. Write the EXEC for the deposit rate.
      Expected: 2008 | 4.66

   2. Create gold.usp_crescimento_pib with the parameter @ano_inicio INT.
      Show GDP growth from that year onwards.
      Teste: EXEC gold.usp_crescimento_pib @ano_inicio = 2020;

   3. Change the procedure from exercise 2 to have the default
      @ano_inicio INT = 2000, and run it without a parameter.

   4. List the procedures in the database.
      Hint: SELECT ... FROM sys.procedures
   ===================================================================== */


/* =====================================================================
   SOLUTIONS
   ===================================================================== */

-- Solution 1
EXEC gold.usp_maximo_serie @nome_curto = N'Taxa de novos depósitos até 1 ano';
GO

-- Solutions 2 and 3 (already with the default value)
CREATE OR ALTER PROCEDURE gold.usp_crescimento_pib
    @ano_inicio INT = 2000
AS
BEGIN
    SET NOCOUNT ON;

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
    WHERE ano >= @ano_inicio          -- filters AFTER the LAG, so 2000 still has its previous year
      AND ano_anterior IS NOT NULL
    ORDER BY ano DESC;
END;
GO

EXEC gold.usp_crescimento_pib @ano_inicio = 2020;
EXEC gold.usp_crescimento_pib;      -- uses 2000

-- Solution 4
SELECT SCHEMA_NAME(schema_id) AS esquema, name AS procedure_nome, create_date
FROM sys.procedures
ORDER BY name;
