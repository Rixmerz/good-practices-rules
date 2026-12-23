---
paths:
  - "**/*.sql"
---
<!-- Installed by good-practices-rules. Edit the package, not this copy: the next install replaces it. -->
# Good practices: SQL (any engine)

In an Oracle project (`VARCHAR2`, packages, `DBMS_*`), read `plsql.md` in this folder too.

Follow the dialect of the project: look at its other `.sql` files, its driver and its migrations tool. The rules marked Postgres follow squawk, its migration linter; other engines have the same trap under other names.

## Queries
- **`DELETE` and `UPDATE` have a `WHERE`.** If every row is meant, say so in a comment.
- Never `SELECT *`; list the columns.
- Compare with `IS NULL`, never `= NULL`. Don't use `NOT IN` with a subquery that can return `NULL`; use `NOT EXISTS`.
- Write joins out: `INNER JOIN`, `LEFT JOIN`, with a condition that involves every joined table.
- Qualify every column when a query reads more than one table.
- Write `UNION ALL` or `UNION DISTINCT`, whichever you mean. Don't use `DISTINCT` together with `GROUP BY`.
- Remove unused CTEs and aliases.
- Dynamic SQL binds its values (`EXECUTE ... USING`, `sp_executesql`); never concatenate them.

## Migrations
- **Add a required column in steps**: nullable or with a default, backfill, then `NOT NULL` (Postgres: squawk `adding-required-field`).
- **Don't drop or rename a column or table that running code still uses** (squawk `ban-drop-column`, `renaming-column`), and don't change a column's type in place.
- Postgres: create indexes with `CONCURRENTLY`, outside a transaction (squawk `require-concurrent-index-creation`).
- Postgres: add foreign keys and checks as `NOT VALID`, then `VALIDATE CONSTRAINT` in another transaction (squawk `constraint-missing-not-valid`).
- Postgres: `timestamptz`, not `timestamp` (squawk `prefer-timestamptz`), and `bigint` keys, not `int` (squawk `prefer-bigint-over-int`).
- Never edit a migration that already ran; add another.
