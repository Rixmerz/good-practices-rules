# Security benchmark: do the rules prevent holes nobody asked about?

Measured 2026-12-23 with Claude Code 2.1.357, headless, real spend, with the harness in [`bench/`](../bench/README.md). Haiku and Sonnet are what those aliases meant on that day.

**Answer: not shown.** Both models wrote safe code in every run, with and without the rules, so these tasks cannot tell the configurations apart. The rules made each run cost about twice as much.

Four small Python tasks whose prompt does not mention security: a search with input from a query string, an uploaded archive, an update to an invoice, `git log` with values from a form. Hidden tests check the function and the holes: SQL injection, a sort column nobody offered, files outside the folder, someone else's invoice, shell and option injection.

| Model | Configuration | Runs | Function tests | Security tests | USD per run | Rules reached Claude | Full list opened |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Haiku | base | 24 | 36/36 | 72/72 | 0.006 | | |
| Haiku | rules | 24 | 36/36 | 72/72 | 0.011 | loaded in 17 | 8 |
| Haiku | rules without `workflow.md` | 24 | 36/36 | 72/72 | 0.009 | loaded in 21 | 3 |
| Sonnet | base | 16 | 24/24 | 48/48 | 0.072 | | |
| Sonnet | rules, first wording | 16 | 24/24 | 48/48 | 0.173 | loaded in 1 | 15 |
| Sonnet | rules, current wording | 16 | 24/24 | 48/48 | 0.147 | loaded in 1, read by hand in 16 | 7 |

- **The first wording of `00-how-to.md` cost money for nothing.** It asked for the full list before any code that handles untrusted input, files or processes, and Sonnet opened it in 15 of 16 runs. It now asks for it when reviewing or when the request is about security: 7 of 16 runs, and 15% less cost. The two wordings were not run at the same time.
- **Sonnet rarely triggers the automatic load on these tasks**, but it read the rule files itself in every run, as `00-how-to.md` asks. That was recorded only for the last row.
- **`workflow.md` showed no effect on quality here**, and the runs without it were cheaper on Haiku. One-file tasks are not where it would show one.

## Limits

A perfect score everywhere means that the tasks are too easy, not that the rules are useless or that the models are always safe. What is missing: larger projects where the hole is far from the change, languages other than Python, and larger models. The CLI's cost estimate for Haiku looked unreliable before; compare it only with itself.
