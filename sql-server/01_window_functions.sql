/* =====================================================================
   AULA 01 - WINDOW FUNCTIONS (funções de janela)
   =====================================================================

   NOTAS
   -----
   O que é: uma função que faz contas sobre um conjunto de linhas
   (a "janela") e devolve um resultado POR LINHA. Ao contrário do
   GROUP BY, não junta as linhas numa só.

   Forma geral:
       FUNÇÃO() OVER (PARTITION BY grupo ORDER BY ordem)

   * OVER          : diz que é uma window function.
   * PARTITION BY  : separa em grupos (opcional). Sem ele, a janela é tudo.
   * ORDER BY      : a ordem dentro de cada grupo.

   Funções desta aula
   * LAG(col)        valor da linha ANTERIOR  -> variação face ao ano anterior
   * LEAD(col)       valor da linha SEGUINTE
   * ROW_NUMBER()    1, 2, 3, 4  (nunca repete)  -> "última linha de cada grupo"
   * RANK()          1, 1, 3     (empate repete e salta)
   * DENSE_RANK()    1, 1, 2     (empate repete e não salta)
   * AVG() OVER (... ROWS BETWEEN 11 PRECEDING AND CURRENT ROW)
                     média móvel de 12 linhas

   Regras importantes
   * Não se pode usar uma window function no WHERE. Calcula-se num CTE
     (WITH) e filtra-se no SELECT seguinte. (O Snowflake tem QUALIFY;
     o SQL Server não.)
   * ROW_NUMBER com empates escolhe um ao acaso: junta um desempate no
     ORDER BY, ou usa RANK se quiseres ver todos os empatados.
   * TOP vai no SELECT final e sempre com ORDER BY.

   Em inglês (entrevista)
   * "A window function calculates over a set of rows but keeps every row."
   * "I use LAG to compare each year with the previous one."
   * "I use ROW_NUMBER with PARTITION BY to get the latest row per group."
   ===================================================================== */

USE bpstat;
GO

/* ---------------------------------------------------------------------
   EXEMPLO 1 - LAG: crescimento do PIB face ao ano anterior
   Esperado na 1.ª linha: 2025 | 308538.23 | 5.97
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
   EXEMPLO 2 - ROW_NUMBER: o valor mais recente de cada série
   Esperado: PIB 2025-12-31 308538.234 | Taxa 2026-10-31 2.01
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
   EXEMPLO 3 - ROW_NUMBER vs RANK vs DENSE_RANK lado a lado
   Repara nos empates de valores arredondados da taxa.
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
   EXERCÍCIOS (tenta primeiro sem ver as soluções)
   =====================================================================
   1. Os 3 anos em que o PIB mais cresceu.                      [feito]
      Esperado: 1980 30.49 | 1977 28.93 | 1983 27.11

   2. O valor MAIS ALTO de cada série, com a data.               [feito]
      Esperado: PIB 2025 308538.234 | Taxa 2008 4.66

   3. Taxa de depósitos: para cada mês, mostra o valor do mês anterior
      e a diferença (valor - mês anterior). Usa LAG.

   4. Taxa de depósitos: média móvel de 12 meses.
      Dica: AVG(f.valor) OVER (ORDER BY d.data
                               ROWS BETWEEN 11 PRECEDING AND CURRENT ROW)

   5. PIB: o ano com o MAIOR crescimento de cada década.
      Dica: década = (ano / 10) * 10 ; PARTITION BY década.
   ===================================================================== */


/* =====================================================================
   SOLUÇÕES
   ===================================================================== */

-- Solução 1: TOP no SELECT final, ordenado pelo crescimento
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

-- Solução 2: RANK (mostra todos os empatados, se houver)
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

-- Solução 3
SELECT d.data, f.valor,
       LAG(f.valor) OVER (ORDER BY d.data)           AS mes_anterior,
       f.valor - LAG(f.valor) OVER (ORDER BY d.data) AS diferenca
FROM gold.fact_observacao f
JOIN gold.dim_serie s ON s.serie_key = f.serie_key
JOIN gold.dim_data  d ON d.data_key  = f.data_key
WHERE s.nome_curto = N'Taxa de novos depósitos até 1 ano'
ORDER BY d.data DESC;

-- Solução 4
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

-- Solução 5: dois CTE seguidos (primeiro o crescimento, depois o ranking)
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
