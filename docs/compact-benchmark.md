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

- **Compact loses nothing measurable.** Full and compact scored the same on every one of the nine tasks and failed the same two hidden tests. Compact cost 17% less (0.352 against 0.424), and less on every task. Lint findings per run were the same within noise (1.30 against 1.33).
- **The rules raise quality; ponytail lowers cost.** Every configuration with the rules beat base. ponytail alone was the cheapest and fastest, but wrote about half the tests of its own.
- **Together they did best.** Compact rules with ponytail had the most hidden tests passed and cost less than either form of the rules alone.
- **The front end held in every configuration.** All six passed all 45 hidden tests on each of the three screens, including without a guide and without an example screen to imitate.

## Limits

Three runs per task show large differences, not small ones. The tasks are small (one to a few files) and the design system has four components; a large project was not measured. hook-n-hooks and other plugins were not enabled.
