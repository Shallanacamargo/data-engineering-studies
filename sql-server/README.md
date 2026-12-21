# T-SQL (SQL Server)

Curso prático de T-SQL feito sobre os dados do projeto BPstat, a caminho da certificação **DP-700 (Microsoft Fabric Data Engineer)**.
Cada aula é um ficheiro `.sql` com três partes: **notas** (para que serve), **exemplo** (para correr) e **exercícios** (com soluções no fim).

Para preparar o computador, vê [INSTALACAO.md](INSTALACAO.md).

## Como usar

1. Abre o ficheiro no SSMS, ligado a `localhost`.
2. Lê as notas no topo, corre o exemplo com **F5** (ou seleciona só um bloco e carrega em F5).
3. Resolve os exercícios sem olhar para a solução. Depois compara.
4. No fim da aula: `git pull --no-edit`, `git add`, `git commit`, `git push`.

## Aulas

| N.º | Ficheiro | Tema | Estado |
| --- | --- | --- | --- |
| 00 | `00_preparacao.sql` | Base `bpstat`, modelo em estrela e carga dos CSV (staging) | Feito |
| 01 | `01_window_functions.sql` | LAG, LEAD, ROW_NUMBER, RANK, DENSE_RANK, médias móveis | Em curso |
| 02 | `02_stored_procedures.sql` | Stored procedures e parâmetros | Próxima |
| 03 | — | Carga incremental com MERGE | Por fazer |
| 04 | — | Índices e planos de execução | Por fazer |
| 05 | — | Transações e TRY/CATCH | Por fazer |

## Resumo para entrevistas

| Conceito | Para que serve | Frase em inglês |
| --- | --- | --- |
| Modelo em estrela | Factos (números) no centro, dimensões (quem, quando) à volta | *A star schema has a fact table in the middle and dimension tables around it.* |
| Chave primária | Não deixa repetir linhas com a mesma chave | *A primary key makes each row unique.* |
| Chave estrangeira | Só aceita valores que existem na outra tabela | *A foreign key keeps the tables consistent.* |
| Staging | Carregar primeiro numa tabela temporária, validar, e só depois na final | *I load the data into a staging table first.* |
| CTE (`WITH`) | Dá nome a uma consulta para a usar a seguir; deixa o código legível | *A CTE is a named query I can reuse in the next step.* |
| Window function | Faz contas sobre um grupo de linhas sem as juntar numa só | *A window function calculates over a set of rows but keeps every row.* |
| `PARTITION BY` | Separa as linhas em grupos (como um GROUP BY que não junta) | *PARTITION BY splits the rows into groups.* |
| `LAG` / `LEAD` | Vai buscar o valor da linha anterior / seguinte | *LAG returns the value from the previous row.* |
| `ROW_NUMBER` | Numera 1, 2, 3… sem repetir; bom para "a última linha de cada grupo" | *I use ROW_NUMBER to get the latest row per group.* |
| `RANK` | Empates repetem o número e o seguinte salta: 1, 1, 3 | *RANK gives ties the same number and skips the next one.* |
| `DENSE_RANK` | Empates repetem e não salta: 1, 1, 2 | *DENSE_RANK does not skip numbers.* |
| Stored procedure | Consulta guardada no servidor, com nome e parâmetros | *A stored procedure is saved code I can run with parameters.* |

## Erros que já cometi (e não quero repetir)

- **`TOP` dentro do `WITH`**: corta as linhas antes de calcular. O `TOP` vai no `SELECT` final, sempre com `ORDER BY`.
- **`TOP` sem `ORDER BY`**: devolve linhas quaisquer. *TOP without ORDER BY returns any rows.*
- **Window function no `WHERE`**: não é permitido. Usa um CTE e filtra no `SELECT` seguinte. O SQL Server não tem `QUALIFY` (o Snowflake tem).
- **Empates no `ROW_NUMBER`**: escolhe um ao acaso. Junta um desempate no `ORDER BY` (por exemplo `d.data DESC`) ou usa `RANK`.
