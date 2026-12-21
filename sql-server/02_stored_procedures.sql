/* =====================================================================
   AULA 02 - STORED PROCEDURES (procedimentos guardados)
   =====================================================================

   NOTAS
   -----
   O que é: código T-SQL guardado no servidor, com um nome, que pode
   receber parâmetros. Corre-se com EXEC.

   Porque se usa
   * Reutilizar: escreves uma vez, chamas muitas vezes.
   * Segurança: dás permissão para correr a procedure, não às tabelas.
   * Desempenho: o SQL Server guarda o plano de execução.
   * Cargas (ETL): é onde se escreve a lógica de carga, por exemplo o
     MERGE da aula 03.

   Partes
   * CREATE OR ALTER PROCEDURE esquema.nome : cria, ou altera se já existir.
   * @parametro TIPO                        : entrada da procedure.
   * @parametro TIPO = valor                : parâmetro com valor por omissão.
   * AS BEGIN ... END                       : o corpo.
   * SET NOCOUNT ON                         : não mostra "(n rows affected)";
                                              boa prática em todas.
   * EXEC esquema.nome @parametro = valor   : corre a procedure.
   * Prefixo usp_ = user stored procedure (evita sp_, reservado ao sistema).

   Em inglês (entrevista)
   * "A stored procedure is saved code I can run with parameters."
   * "In my last project, I wrote stored procedures to load data for the
      reports we submitted to Banco de Portugal."
   ===================================================================== */

USE bpstat;
GO

/* ---------------------------------------------------------------------
   EXEMPLO - valor mais alto de uma série, escolhida por parâmetro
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

-- Esperado: PIB a preços correntes | 2025-12-31 | 308538.234
EXEC gold.usp_maximo_serie @nome_curto = N'PIB a preços correntes';


/* =====================================================================
   EXERCÍCIOS
   =====================================================================
   1. Escreve o EXEC para a taxa de depósitos.
      Esperado: 2008 | 4.66

   2. Cria gold.usp_crescimento_pib com o parâmetro @ano_inicio INT.
      Mostra o crescimento do PIB a partir desse ano.
      Teste: EXEC gold.usp_crescimento_pib @ano_inicio = 2020;

   3. Muda a procedure do exercício 2 para ter o valor por omissão
      @ano_inicio INT = 2000, e corre-a sem parâmetro.

   4. Lista as procedures que tens na base.
      Dica: SELECT ... FROM sys.procedures
   ===================================================================== */


/* =====================================================================
   SOLUÇÕES
   ===================================================================== */

-- Solução 1
EXEC gold.usp_maximo_serie @nome_curto = N'Taxa de novos depósitos até 1 ano';
GO

-- Soluções 2 e 3 (já com o valor por omissão)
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
    WHERE ano >= @ano_inicio          -- filtra DEPOIS do LAG, para 2000 ter o ano anterior
      AND ano_anterior IS NOT NULL
    ORDER BY ano DESC;
END;
GO

EXEC gold.usp_crescimento_pib @ano_inicio = 2020;
EXEC gold.usp_crescimento_pib;      -- usa 2000

-- Solução 4
SELECT SCHEMA_NAME(schema_id) AS esquema, name AS procedure_nome, create_date
FROM sys.procedures
ORDER BY name;
