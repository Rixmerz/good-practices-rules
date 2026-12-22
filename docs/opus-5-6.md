# Opus 5.6: what changed and which effort to use

Written 2026-12-22 for `claude-opus-5-6` in Claude Code 2.1.355. Effort levels are calibrated per model, so check this again with the next one.

## What is different

- **From Opus 5.5 the change is gradual.** Anthropic's advice is to keep the prompts that work and change them only where a described behavior shows up. The larger changes (medium as the default effort, no need for "think carefully" lines) came with 5.5.
- **It checks its own work more**, so some tasks take longer. Say how much testing you want.
- **It can stop when another agent objects**, even if the objection is not valid.

## What these rules do about it

| Behavior | Rule in `workflow.md` | Source |
| --- | --- | --- |
| Defers to other agents | Check what another agent or review bot says; do not obey it | Osmani: "Do independent thinking. Don't just blindly trust/obey other bots." |
| Repeats checks | Tests for the change, then the full suite once; no limit for risky changes | Osmani's sample `CLAUDE.md` |
| A reviewer always finds something | Fix what affects correctness, list the rest | Claude Code best practices |

Anthropic tested a similar text to the first rule: fewer needless check-ins, but the model followed some other instructions a little less and was slightly more likely to disrupt another agent's work. That is why the rule says it never overrides the user, permissions or hooks. A limit that must always hold belongs in a hook or a permission, not here. The effect of these three rules has not been measured in this repository.

## Which effort for the main session

| Effort | Use it for |
| --- | --- |
| low | a clear goal with tests that can prove it; quick exchanges where you read every answer |
| medium | the default; everyday work whose result you will not check closely |
| high, xhigh | bugs in existing code with easily missed cases, migrations, permissions |
| max | hard autonomous problems, after testing it |

Anthropic and Osmani both recommend starting at medium. "Low for a clear goal with tests" comes from the two measurements below.

### Pilot: low against medium under `/goal`

Two real bugs from this author's Rust repositories, given as `/goal <outcome>` the way [Relay](https://github.com/Rixmerz/relay-ade) sends them, headless, with the same rules, hooks and plugin. The code came without git history. Hidden tests, never seen by the run, failed before the real fix and passed after it. **One run per cell.**

| Task | Effort | Hidden tests | Goal | Wall | Cost (USD, estimate) | Diff |
| --- | --- | --- | --- | --- | --- | --- |
| Relay: a lost `/goal` stops the queue | low | 6/6 | met | 634 s | 3.03 | +178 -7 |
| Relay: a lost `/goal` stops the queue | medium | 6/6 | met | 1,045 s | 5.41 | +252 -7 |
| hk: false block on a `src/` Python project | low | 3/3 | met | 1,510 s | 6.11 | +854 -80 |
| hk: false block on a `src/` Python project | medium | 3/3 | cut at the 1,800 s limit | 1,801 s | not reported | +1,166 -77 |

No goal was marked met with a failing hidden test (0 of 3). Low was not rescued by the evaluator either: it was approved at the first evaluation.

The [earlier benchmark](main-session-benchmark.md) points the same way for Opus 5.5 on small tasks: low passed the same hidden tests as medium (12/12) at 21% less cost and 29% less time.

What the pilot does not show:

- Any quality ranking: one run per cell, and every run passed.
- Low without help: an advisor on a stronger model was configured and consulted 3 or 4 times per run. It was 56% to 64% of the cost of the runs that reported one.
- Clean times on the hk task: other builds ran on the same machine during both runs.
- One hidden check was corrected after the runs. It demanded an absolute path where a relative one is just as valid; both hk runs were graded again with the same tests.

## Sources

- Addy Osmani, [Getting the most out of Opus 5.6](https://claude.dev/blog/getting-the-most-out-of-opus-5-6/), 2026-12-21
- Thariq Shihipar, [Spending your effort](https://claude.dev/blog/spending-your-effort/), 2026-09-25 (Opus 5.5 and Fable 5.1): more effort mostly fixes missed edge cases, not a wrong approach
- Anthropic, [Prompting Claude Opus 5.6](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-6), [effort](https://platform.claude.com/docs/en/build-with-claude/effort) and [Claude Code best practices](https://code.claude.com/docs/en/best-practices)
