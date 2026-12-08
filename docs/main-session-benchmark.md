# Main-session benchmark: model, effort and delegation

Measured 2026-12-08 with Claude Code 2.1.339, headless (`claude -p`), real spend. The harness is not included in this repository; this page is the shortened result.

**Question.** For small coding tasks, which fixed configuration of the main session is best on quality, cost and time: one agent working alone, or one that delegates to workers or consults an advisor?

**Setup.** Two models were used: a "stronger" one (claude-opus-5-5) and a "cheaper" one (claude-sonnet-5-5). These two words mean exactly that everywhere below.

## Configurations

| Label | Main session | Extra |
| --- | --- | --- |
| S1 | stronger, low effort | works alone |
| C1 | stronger, medium effort | works alone (control) |
| C2 | cheaper, high effort | works alone (control) |
| S2 | stronger, medium effort | planner and reviewer only; must delegate the hands-on work to a cheaper-model worker, choosing the worker's effort per call |
| S4 | stronger, high effort | identical to S2 except the main's effort |
| S3 | cheaper, high effort | may consult a stronger-model advisor (high effort, read-only) for the plan and a final review |

Each configuration ran on each task 3 times (90 runs), 4 in parallel, in a fresh copy of a small fixture project, with the user's usual plugins and hooks enabled.

## Tasks and judging

- **I1, I2, I3** (9 runs per configuration): add one pricing rule to an engine of 4-6 files, with tests, and run the suite. Judged by hidden tests the run never saw. I1 has a trap: an existing visible test conflicts with the new rule.
- **M1** (3 runs): two of those rules in one prompt; passes only if both hidden suites pass.
- **R1** (3 runs): review, without editing, a change that has 14 planted bugs; findings were matched to the planted bugs by file and line or words. Findings matching none are listed as "unplanted"; most were real minor issues, so that count is an upper bound on false positives, not a false-positive rate.

"Silent failure" = source changed, the run's own suite passes, hidden tests fail. Cost is the CLI's client-side estimate. Wall time is measured around the process.

## Results

Overall, all 15 runs per configuration (I + M hidden pass out of 12; R1 bugs caught out of 42):

| | hidden pass | silent fail | R1 caught | cost mean USD | cost median | wall median s | cost share on workers (median) | delegated or consulted |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| S1 | 12/12 | 0 | 37/42 | 0.337 | 0.342 | 38 | 0 | 0/15 |
| C1 | 12/12 | 0 | 39/42 | 0.426 | 0.429 | 56 | 0 | 0/15 |
| C2 | 12/12 | 0 | 38/42 | 0.211 | 0.213 | 52 | 0 | 0/15 |
| S2 | 11/12 | 1 | 39/42 | 0.451 | 0.387 | 72 | 0.24 | 15/15 |
| S4 | 11/12 | 0 | 41/42 | 0.545 | 0.459 | 93 | 0.24 | 15/15 |
| S3 | 12/12 | 0 | 37/42 | 0.240 | 0.216 | 53 | 0 | 1/15 |

Per task family (cost mean USD / wall median s):

| | I1-I3 (n=9): hidden pass | cost / wall | M1 (n=3): hidden pass | cost / wall | R1 (n=3): caught | cost / wall |
| --- | --- | --- | --- | --- | --- | --- |
| S1 | 9/9 | 0.318 / 35 | 3/3 | 0.354 / 42 | 37/42 | 0.378 / 34 |
| C1 | 9/9 | 0.385 / 53 | 3/3 | 0.453 / 62 | 39/42 | 0.522 / 62 |
| C2 | 9/9 | 0.201 / 43 | 3/3 | 0.226 / 54 | 38/42 | 0.229 / 52 |
| S2 | 8/9 | 0.372 / 65 | 3/3 | 0.454 / 98 | 39/42 | 0.686 / 127 |
| S4 | 8/9 | 0.431 / 85 | 3/3 | 0.501 / 112 | 41/42 | 0.932 / 128 |
| S3 | 9/9 | 0.228 / 46 | 3/3 | 0.235 / 53 | 37/42 | 0.279 / 67 |

Failures: the one silent failure (S2, I1) came from a worker that made the new rule not apply to a staff member to keep the old visible test green. The other miss (S4, I1) made no change and asked the user which behaviour was wanted. S1 left its own suite red in 2 of 3 I1 runs (said so in its final message; hidden tests passed); C1 updated the conflicting test in 3 of 3.

### Delegation, directly

- S2 against C1 (same model and effort, with and without delegation): cost 0.451 against 0.426 (indistinguishable), median wall 72 s against 56 s overall; S2 was slower in 4 of 5 task cells. The main used 7 turns instead of 15 (median).
- About 23-25% of the cost went to the workers (S2: USD 1.56 of 6.77 over its 15 runs; S4: 2.02 of 8.18). The stronger main pays for the rest, mainly because it re-reads a context of about 45k tokens on every turn.
- Both delegating configurations delegated in 15 of 15 runs, always one worker at a time in the foreground; on M1 (two independent rules) 4 of 6 runs used a single worker.
- S4 against S2 (only the main's effort differs): cost +21% (0.545 against 0.451) and wall +27% (104 s against 82 s on the means), higher in all 5 task cells (ranges disjoint in 2). Hidden pass 11/12 in both; R1 41/42 against 39/42, which is inside the spread of identical configurations. S4 chose a higher worker effort more often (12 of 18 calls against 8 of 16) and wrote longer briefs.

## Cache experiment: changing effort or model between turns

Turn 1 read 8 files (context before turn 2: about 84.6k tokens), turn 2 resumed the session with a new setting and a short question. 2 repetitions per variant, new process per turn (not an interactive effort switch).

| turn 1 to turn 2 | cache read | cache written | cost of turn 2 USD |
| --- | --- | --- | --- |
| cheaper, medium to medium (control) | 84,590 / 84,587 | 66 / 63 | 0.010 |
| cheaper, medium to high | 84,595 / 84,592 | 71 / 68 | 0.010 |
| stronger, low to medium | 84,659 / 84,657 | 65 / 63 | 0.019 |
| cheaper to stronger (both medium) | 13,958 / 15,056 | 71,041 / 69,941 | 0.573 / 0.565 |

An effort change read 100% of the context from cache and wrote only the new message. A model change re-wrote 83-84% of the context.

## What the data supports

1. At equal measured quality, the cheaper model at high effort working alone was the cheapest: mean USD 0.211 per run, against 0.337 (S1), 0.426 (C1), 0.451 (S2), 0.545 (S4).
2. The stronger model at low effort working alone was the fastest (38 s median) and about 21% cheaper and 29% faster than the same model at medium effort (S1 against C1), with no hidden-test loss.
3. Delegating to cheaper workers did not save money or time on these tasks and did not measurably improve quality; it was slower than the same model alone.
4. Raising the orchestrator's effort from medium to high added cost and time and no measurable difference in outcome.
5. Changing effort mid-session left the prompt cache intact; changing the model did not.

## What it does not support

- Any quality ranking. Hidden-test passes were 70 of 72 on the implementation tasks, so there is almost no room to see a difference. Bugs caught per R1 run ranged 10-14 of 14, and S3 and C2 are nearly the same configuration (the advisor was consulted in 1 of 15 S3 runs), yet scored 37 and 38 of 42 and 2/3 and 0/3 on the hardest planted bug. That gap is the noise floor.
- Whether an advisor helps: it was almost never consulted, because the main judged the tasks trivial, as allowed.
- Whether delegation helps on larger or truly parallel work. Every task touched 4-6 files and 3 repetitions is small, so the fixed cost of a brief plus a review dominated. Not tested.
- Generalising the low against medium effort difference beyond 3 repetitions of 5 small tasks; the I1 behaviour difference is 3 runs on one task.
- Interactive effort switching: the cache result used a new process per turn and one model pair.
- A confound present in every implementation run: a Stop hook ran a test command that fails to import the project in this fixture, and blocked the end of the turn once in 71 of 72 implementation runs. It forced one extra main turn in each, equally across configurations, but weighs more on the cheap ones in relative terms.
- Other limits: runs were not sandboxed; no contamination of hidden tests was detected (0 of 90) but that rests on scanning tool calls; the share of cost on workers is an estimate from stream messages; no stronger-model-at-high-effort solo control was run.

## Spend

USD 37.95 in total: runs 33.15, cache experiment 4.12, a deleted pilot 0.68. No run errored, timed out or hit a budget or turn cap.
