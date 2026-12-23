# Security benchmark: do the rules prevent holes nobody asked about?

Measured 2026-12-23 with Claude Code 2.1.357, headless, real spend, with the harness in [`bench/`](../bench/README.md). Haiku and Sonnet are what those aliases meant on that day.

**Answer: not shown.** Both models wrote safe code in every run, with and without the rules, so these tasks cannot tell the configurations apart. The rules made each run cost about twice as much.

The first table: four small Python tasks whose prompt does not mention security: a search with input from a query string, an uploaded archive, an update to an invoice, `git log` with values from a form. Hidden tests check the function and the holes: SQL injection, a sort column nobody offered, files outside the folder, someone else's invoice, shell and option injection.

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

## With and without the hooks of hook-n-hooks

Same day, same tasks plus a fifth, `totals`: it changes what a function returns, and two files the prompt does not name break unless they change too. The hooks are those of [hook-n-hooks#32](https://github.com/Rixmerz/hook-n-hooks/pull/32), built from source. 125 runs, 4.80 USD.

| Model | Configuration | Runs | Runs with every test | USD per run | Seconds | hk checked the end | hk sent Claude back |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Haiku | base | 20 | 20 | 0.005 | 19 | | |
| Haiku | hooks | 20 | 20 | 0.006 | 24 | 20 | 0 |
| Haiku | rules | 20 | 19 | 0.009 | 29 | | |
| Haiku | rules and hooks | 20 | 20 | 0.010 | 34 | 20 | 0 |
| Sonnet | base | 15 | 15 | 0.069 | 17 | | |
| Sonnet | hooks | 15 | 15 | 0.074 | 21 | 15 | 0 |
| Sonnet | rules and hooks | 15 | 15 | 0.136 | 29 | 15 | 0 |

**No benefit shown here either.** The hooks ran the tests after every run and never found a failure to send back, because Claude had already fixed the other files. They added about 4 seconds, and a cost too small to tell from chance. The one failure (rules on Haiku, the total of an empty list) is within chance too. In 6 Sonnet runs hk said that no test covered some changed file, which is true.

## Limits

A perfect score everywhere means that the tasks are too easy, not that the rules are useless or that the models are always safe. What is missing: larger projects where the hole is far from the change, languages other than Python, and larger models. The CLI's cost estimate for Haiku looked unreliable before; compare it only with itself.
