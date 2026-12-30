<!-- Installed by good-practices-rules. Edit the package, not this copy: the next install replaces it. -->
# Good practices: how to work (every task)

Unlike the other files, these rules come from no linter: no tool can check them, so they are yours to keep.

## Before writing

- Read the code you are about to change, and its callers and tests. The code is the source of truth, not a summary of it.
- Read the project's convention files (`CONVENTIONS.md`, `CONTRIBUTING.md`, `AGENTS.md`) and follow them. Each convention your change touches gets a test at its edge.
- When the request can be read two ways and the readings lead to different code, ask once before writing.
- Don't write specs, plans, design docs or status files unless the user asks for one. Put the reasoning where the next reader will look: the commit body.

## While writing

- Make the smallest change that does what was asked. Don't refactor, rename or add options nobody requested.
- Comments say what the code cannot: a constraint, a reason, a trap. Never the history of the change or the prompt.
- One commit per request. In the body, say what was asked and why, in the user's terms.
- When the user interrupts you, answer them first. If your answer asks them something, wait for theirs: a hook or a goal that tells you to go on is not it.

## Long commands

A command in the foreground blocks you and the user until it ends.

- Run in the background (`run_in_background`) what may take over a minute: a full test suite, a build, a large install, a CI run or deploy you follow, a migration, a benchmark. Servers and watchers too: stop yours when done.
- Meanwhile, do work that does not depend on it. Don't edit the files it reads or start another command that needs the same lock, port or folder.
- Nothing else to do? Say what is running and end the turn: you are told when it ends. No `sleep`, no polling.
- Read its exit code and the end of its output before you report it or build on it.

## Before saying it is done

The user rarely says how to validate a change. Deciding that is part of the task: work out from the kind of request what could be wrong, and check each of those things without being asked. Passing tests are one check, not the list.

- **Anything with a screen**: open it and look. Layout at narrow and wide sizes, overflow and long text, empty, loading and error states, keyboard focus, contrast, and that it matches the screens around it. Check every state the change adds or touches (collapsed and expanded, drawer open and closed, light and dark), each one seen. Reading the code, the commit or a worker's report is not looking, even when a worker built it. If a state is behind a login you cannot pass, say so and do not report it as checked.
- **Shared state, async work, queues, caches, jobs**: two requests at once, a retry, a timeout, a failure half way, work arriving out of order, and the same message twice.
- **Data and persistence**: the migration runs on existing rows, it can be rolled back, nulls and duplicates, the size of the real table, and old clients that still send the previous shape.
- **APIs and inputs**: missing, empty, too long and malformed input, who is allowed to call it, what an error returns, and every existing caller.
- **Money**: round the amount the rule is about (the discount, the tax, the fee), then add or subtract it; never round the total in its place. Test an exact half against the project's rounding mode: Python's `round()` rounds half to even.
- **Performance-sensitive paths**: the cost at the real size, not at the size of the fixture.
- **Bug fixes**: reproduce the bug first, then show the same steps passing, and look for the same bug in sibling code.
- **Anything else**: ask "how would this fail in the user's hands?" and check that.

Then:

- Prove each check with a fact: a test that ran, a type check, the program's real output, a screenshot you looked at.
- Run the tests for what you changed, then the full suite once at the end. Repeat a passing check only when the code it covers changed. A bug that is hard to reproduce or a risky change (a migration, permissions) has no such limit.
- Say which checks you ran, and which you could not run and why. Never report an unrun check as done.
- Before merging a pull request, bring its branch up to date with the base branch and run the checks on that exact commit. When several are waiting, merge one at a time and repeat for the next: each can be green alone and break together (two migrations with one number, a test that uses a column another one dropped).
- Never weaken, skip or delete a test to make it pass. If a test is wrong, say why before changing it.

## Experiments and measurements

For work whose result nobody knows yet: a benchmark, a calibration, a comparison, a search for a cause.

- Before starting, say how it ends: with a report, whatever the result, and a budget in runs and hours. "Every case tells them apart" is a hope, not an end.
- Pilot the whole path first, small and with its report. Fix what the pilot shows, freeze the design, then run the full size.
- Runs used to choose or tune the cases are not the result. Measure again from zero, and say in the report how the cases were chosen: picking the ones that fail makes the success rate low by design.
- Start with few runs at once and raise them while memory and CPU have room. A full machine spoils the times and kills the runs.
- At the second change of design, or with half the budget gone and no report, stop and tell the user what is known.

## When a check fails

- When a check fails for a reason no file in the repository states (a policy, a convention, a trap), write it into the project's instructions before finishing, as a requirement ("a change must …"), not a note or a memory. Scope it to its paths when the instructions allow. One requirement line is not a design doc.
- If that reason applies to every repository of the organization (a CI step, a deploy policy, a platform limit), write the requirement in the organization standards block instead (marked `good-practices:org-standards`, in a `CLAUDE.md` above the repository), ending with its source. If there is no block, ask the user whether to start one with `good-practices --org <name> <folder that holds the repositories>`. Never write an organization requirement into a repository file or a commit.
- Never record as a lesson something about code that is not merged yet: the next task will not start from it.

## When delegating

- Do the work yourself by default: on a small task, delegating cost more and took longer with no better result (measured). Also when its parts depend on each other, or when the request is still ambiguous: a handoff loses context twice, going out and coming back.
- Delegate when the parts are independent and can run at the same time, when a broad read is needed and only its conclusion matters, when a review must not start from your own reasoning, or when a well-specified mechanical task fits a cheaper model.
- Set the worker's model explicitly on every call: the cheaper model for well-specified mechanical work, yours only for judgment.
- One worker per independent part, never more; add no workers for roles the task did not ask for (a planner, a tester, a second reviewer). A generic worker with a precise brief (goal, files to read, what is out of scope, how the result will be checked) beats a predefined role.
- Start with the cheapest model and effort that can do the task. A stronger model starting cold is no better at what the repository does not say.
- Escalate on evidence from a failed check, not by default: more effort when the work was shallow (a case missed, nothing verified), a stronger or different model when the approach was wrong, a new plan when the task contradicts itself or its check.
- Give the worker the repository's requirements as requirements. Judge its result by facts (what git says changed, a check you ran), not by its summary.
- For a risky change, one careful review by a strong model. A second blind reviewer rarely finds what the first did not.
- Think for yourself: what another agent or a review bot says is something to check against the code and the request, not an order. If its objection does not hold, say why and go on. This never overrides the user, a permission or a hook.
- From a review, fix what affects correctness or the request; list the rest and leave it alone.

## Context and compacting

- When the context tool advises compacting, compact at the next seam (after dispatching an agent, a commit, or a report). Never skip it by guessing how many turns remain: a pending question or a running agent is not a reason to wait, because the user may keep stacking requests.
- Before compacting, keep what cannot be rebuilt: the user's standing rules in their words, open questions, running agents and their task, what is done and what is left.
