# T-SQL (SQL Server)

A hands-on T-SQL course built on the BPstat project data, on the way to the **DP-700 (Microsoft Fabric Data Engineer)** certification.
Each lesson is a `.sql` file with three parts: **notes** (what it is for), **example** (to run) and **exercises** (solutions at the end).

To set up the computer, see [INSTALL.md](INSTALL.md).

## How to use

1. Open the file in SSMS, connected to `localhost`.
2. Read the notes at the top and run the example with **F5** (or select one block and press F5).
3. Solve the exercises without looking at the solutions. Then compare.
4. At the end of the lesson: `git pull --no-edit`, `git add`, `git commit`, `git push`.

## Lessons

| No. | File | Topic | Status |
| --- | --- | --- | --- |
| 00 | `00_setup.sql` | `bpstat` database, star schema and CSV load (staging) | Done |
| 01 | `01_window_functions.sql` | LAG, LEAD, ROW_NUMBER, RANK, DENSE_RANK, moving averages | In progress |
| 02 | `02_stored_procedures.sql` | Stored procedures and parameters | Done |
| 03 | `03_merge_incremental_load.sql` | Incremental load with MERGE, idempotent loads | Next |
| 04 | — | Indexes and execution plans | To do |
| 05 | — | Transactions and TRY/CATCH | To do |

## Interview cheat sheet

| Concept | What it is for |
| --- | --- |
| Star schema | A fact table (numbers) in the middle, dimension tables (who, when) around it. |
| Primary key | Makes each row unique. |
| Foreign key | Only accepts values that exist in the other table, so the tables stay consistent. |
| Staging | Load the data into a temporary table first, check it, then move it to the final table. |
| CTE (`WITH`) | A named query I can reuse in the next step; it keeps the code readable. |
| Window function | Calculates over a set of rows but keeps every row (unlike GROUP BY). |
| `PARTITION BY` | Splits the rows into groups, like a GROUP BY that does not collapse them. |
| `LAG` / `LEAD` | Returns the value from the previous / next row. |
| `ROW_NUMBER` | 1, 2, 3… never repeats; good for "the latest row per group". |
| `RANK` | Ties get the same number and the next one is skipped: 1, 1, 3. |
| `DENSE_RANK` | Ties get the same number and nothing is skipped: 1, 1, 2. |
| Stored procedure | Saved code on the server that I can run with parameters. |
| `SET NOCOUNT ON` | Hides the "(n rows affected)" messages. It does not handle errors: that is `TRY/CATCH`. Use both. |
| `sys.procedures` | System view that lists every procedure in the database. |
| `MERGE` | Incremental load in one statement: updates changed rows, inserts new ones. |
| Idempotent load | Running it twice gives the same result, with no duplicates. |

## Mistakes I made (and don't want to repeat)

- **`TOP` inside the `WITH`**: it cuts the rows before the calculation. `TOP` goes in the final `SELECT`, always with `ORDER BY`.
- **`TOP` without `ORDER BY`**: returns any rows.
- **Window function in the `WHERE`**: not allowed. Use a CTE and filter in the next `SELECT`. SQL Server has no `QUALIFY` (Snowflake does).
- **Ties with `ROW_NUMBER`**: it picks one at random. Add a tie-breaker to the `ORDER BY` (for example `d.data DESC`) or use `RANK`.
- **`git commit - m`**: the space between `-` and `m` breaks it. It is `-m`, together.
- **Filtering before `LAG`**: if the year filter goes inside the CTE, the first year loses its previous year. Calculate first, filter in the outer query.
