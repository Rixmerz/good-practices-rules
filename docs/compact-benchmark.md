# Compact rules benchmark: full or compact, alone or with ponytail

Measured 2026-12-10 with Claude Code 2.1.341, headless (`claude -p`), real spend. The harness is not included in this repository; this page is the shortened result.

**Question.** Does dropping each file's "More rules to follow" list (`--compact`) cost quality? And how do these rules compare with, and combine with, [ponytail](https://github.com/DietrichGebert/ponytail) 5.3.3, a plugin that asks Claude to write the minimum?

**Setup.** One model (claude-opus-5-5), isolated from any personal configuration: `--setting-sources project --strict-mcp-config` and no MCP servers. Each run started from a fresh copy of the task's fixture, with only the configuration under test installed in the project.

## Configurations

| Label | Installed |
| --- | --- |
| base | nothing |
| full | these rules, full files |
| compact | these rules, compact files |
| pt | ponytail only |
| full + pt | full rules and ponytail |
| compact + pt | compact rules and ponytail |

## Tasks and judging

Nine small tasks, each run 3 times per configuration (162 runs):

- four Python tasks (an order total, a search filter, a bug fix, coupon rules), judged with pytest and ruff;
- two TypeScript back-end tasks (a retry helper, an HTTP handler), judged with `node --test`;
- three TypeScript front-end tasks: a screen to build with a small design system (4 components, CSS tokens, a money formatter). Once with a design guide and an example screen, once without the guide, once without the guide and without the example screen. The hidden tests check that the screen uses the system's components, tokens and formatter, escapes its data, and writes no raw colours, inline styles or hand-made buttons.

Hidden tests were copied in only after the run ended. Cost is the CLI's client-side estimate.

## Results

| Configuration | Hidden tests | Cost per run (USD) | Time | Input tokens | Output tokens | Test lines written |
| --- | --- | --- | --- | --- | --- | --- |
| base | 241/246 | 0.177 | 30 s | 123,092 | 3,218 | 56 |
| full | 244/246 | 0.424 | 50 s | 302,318 | 5,394 | 60 |
| compact | 244/246 | 0.352 | 50 s | 270,018 | 5,192 | 57 |
| pt | 243/246 | 0.169 | 25 s | 119,903 | 2,475 | 28 |
| full + pt | 244/246 | 0.346 | 35 s | 245,101 | 3,578 | 35 |
| compact + pt | **245/246** | 0.304 | 37 s | 216,387 | 3,629 | 36 |

- **Compact loses nothing measurable against full.** Full and compact scored the same on every one of the nine tasks and failed the same two hidden tests. Compact cost 17% less (0.352 against 0.424), and less on every task. Lint findings per run were the same within noise (1.30 against 1.33).
- **No quality gain can be shown against base.** Every configuration with the rules passed 3 or 4 more tests than base, but 241 against 244 of 246 is within chance (Fisher's exact test, p = 0.45), and the runs with the rules cost about twice as much (0.352 against 0.177 for compact). ponytail alone was the cheapest and fastest, but wrote about half the tests of its own.
- **Together they had the highest count**, by one test, which is also within chance. Compact rules with ponytail cost less than either form of the rules alone.
- **The front end held in every configuration.** All six passed all 45 hidden tests on each of the three screens, including without a guide and without an example screen to imitate.

## Sonnet and Haiku

The Opus tasks never touched a rule that exists only in the long lists, so two tasks were added whose traps are covered only there: `py-traps` (14 hidden tests: a shared list from `dict.fromkeys`, division by zero, naive against aware datetimes, `isclose` against zero without `abs_tol`, a missing or differently cased header) and `ts-traps` (10 hidden tests: `map(parseInt)`, 64-bit ids losing precision, a reused `/g` regex, NaN comparisons). A correct solution passes all of them; a naive one fails 7 in each.

Full and compact, each with and without ponytail, then ran the seven Opus tasks that still apply plus the two trap tasks, twice each, on Sonnet and Haiku: 144 runs.

| Model | full | compact | full + pt | compact + pt |
| --- | --- | --- | --- | --- |
| Sonnet, hidden tests | 150/152 | 149/152 | **152/152** | 150/152 |
| Sonnet, trap tasks | 48/48 | 48/48 | 48/48 | 48/48 |
| Sonnet, cost per run (USD) | 0.168 | 0.137 | 0.145 | 0.128 |
| Haiku, hidden tests | 151/152 | **152/152** | **152/152** | 141/143 |
| Haiku, trap tasks | 48/48 | 48/48 | 48/48 | 38/39 |

- **Compact holds on smaller models too.** Every configuration avoided every trap that only the long lists name, so the pointer is enough. Sonnet's misses are one or two tests in the coupon task, split between full and compact, as on Opus. Compact cost 18% less on Sonnet.
- **One Haiku run failed to build.** Compact with ponytail on `ts-traps` produced code whose tests could not run (counted as 0 of 1), and the same configuration missed one front-end test. ponytail showed no gain on these models.
- Haiku's cost estimate from the CLI looked unreliable and is left out.

## Limits

Three runs per task show large differences, not small ones, and tests of the same run are not independent, which makes the evidence weaker than the counts suggest. Only Python and TypeScript were measured, and no task was about security. The Sonnet and Haiku runs had no configuration without rules. Whether each run had actually loaded the rule files was not recorded. The tasks are small (one to a few files) and the design system has four components; a large project was not measured. hook-n-hooks and other plugins were not enabled.
