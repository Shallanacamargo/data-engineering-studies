/* =====================================================================
   AULA 00 - PREPARAÇÃO: base, modelo em estrela e carga dos dados
   =====================================================================

   NOTAS
   -----
   * Base de dados: bpstat. Esquema: gold (a camada Gold do projeto).
   * Modelo em estrela (Kimball):
       - gold.fact_observacao : os números (um valor por série e por data)
       - gold.dim_serie       : o QUÊ (nome da série, unidade, fonte...)
       - gold.dim_data        : o QUANDO (ano, trimestre, mês...)
   * Grão da tabela de factos: uma linha por série e por data.
   * PRIMARY KEY  : não deixa repetir a mesma chave.
   * REFERENCES   : chave estrangeira; o facto só aceita séries e datas
                    que existam nas dimensões.
   * GO           : separa o script em partes (lotes). É preciso porque
                    CREATE SCHEMA e CREATE PROCEDURE têm de começar um lote.
   * Staging      : os CSV entram primeiro numa tabela temporária (#stg_fact),
                    e só depois vão para a tabela final, já convertidos.
   * A dim_data é criada a partir da chave 20251231 (formato yyyymmdd),
     por isso não precisa de ficheiro próprio.

   Resultado esperado no fim: series = 2, datas = 336, factos = 359.
   ===================================================================== */

-- 1. Base de dados (correr só uma vez)
-- CREATE DATABASE bpstat;
-- GO

USE bpstat;
GO

-- 2. Esquema e tabelas (correr só uma vez)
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

-- 3. Carga (pode correr várias vezes: limpa e volta a carregar)
DELETE FROM gold.fact_observacao;
DELETE FROM gold.dim_data;
DELETE FROM gold.dim_serie;

BULK INSERT gold.dim_serie
FROM 'C:\Users\PrimeIt\Documents\bpstat-data-platform\data\gold\dim_serie.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a');

-- Tira o \r (fim de linha do Windows) que fica na última coluna
UPDATE gold.dim_serie
SET unidade_medida = REPLACE(unidade_medida, CHAR(13), '');

DROP TABLE IF EXISTS #stg_fact;
CREATE TABLE #stg_fact (serie_key INT, data_key INT, valor VARCHAR(50));

BULK INSERT #stg_fact
FROM 'C:\Users\PrimeIt\Documents\bpstat-data-platform\data\gold\fact_observacao.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a');

-- dim_data a partir da chave: CONVERT estilo 112 lê 'yyyymmdd'
INSERT INTO gold.dim_data (data_key, data, ano, trimestre, mes, ano_mes)
SELECT k.data_key, x.d, YEAR(x.d), DATEPART(QUARTER, x.d), MONTH(x.d),
       CONVERT(CHAR(7), x.d, 126)
FROM (SELECT DISTINCT data_key FROM #stg_fact) AS k
CROSS APPLY (SELECT CONVERT(DATE, CONVERT(CHAR(8), k.data_key), 112) AS d) AS x;

-- NULLIF transforma texto vazio em NULL antes de converter para número
INSERT INTO gold.fact_observacao (serie_key, data_key, valor)
SELECT serie_key, data_key,
       CONVERT(FLOAT, NULLIF(REPLACE(valor, CHAR(13), ''), ''))
FROM #stg_fact;

-- 4. Verificação
SELECT
    (SELECT COUNT(*) FROM gold.dim_serie)       AS series,  -- 2
    (SELECT COUNT(*) FROM gold.dim_data)        AS datas,   -- 336
    (SELECT COUNT(*) FROM gold.fact_observacao) AS factos;  -- 359
