# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- `workflow.md`: "Long commands". What is known to be slow (full suites, builds, deploys, benchmarks) runs in the background instead of blocking the session, with what to do meanwhile and when its result counts. The effect of the section has not been measured.

## [0.17.0] - 2026-12-29

### Added

- `workflow.md`: "Experiments and measurements", for work whose result nobody knows yet. It ends with a report and a budget, starts with a small pilot, freezes the design before the full size, and does not count the runs that chose the cases. It comes from a benchmark that went on for hours because its goal was a result ("no case is saturated") and not a report. The effect of the section has not been measured.
- `workflow.md`: after an interruption, answer the user and wait for their reply; a hook or a goal that says to go on is not it.

## [0.16.0] - 2026-12-27

### Changed

- `00-how-to.md`: a script without an extension matches no `paths:`, so its rules never load; read them first.
- `deno.md`, `fresh.md` and `hono.md` carry `priority: 80`: with little room, hook-n-hooks hands over the rules of the language first. Claude Code ignores the field.

### Fixed

- An install replaced a full list you had edited (`.claude/good-practices-full/`) without a word. It now backs it up first and says so, like a rule.
- Two installs at the same time could drop each other from the list of installs, and `--all-projects` skipped the lost one.
- Tests: every frontmatter parses, since one that does not makes Claude Code load the rule everywhere, and a rule loads for every extension the installer knows.
- Tests: the suite stays out of the real git config where `GIT_CONFIG_GLOBAL` is set, as some cloud environments do, and one check no longer fails at random.

## [0.15.0] - 2026-12-23

### Added

- `sql.md`: rules for SQL of any engine and for migrations. `.sql` files no longer get Oracle's PL/SQL rules unless they use Oracle syntax; `plsql.md` keeps the package files.
- Security in the part of each file that loads: SQL and command injection in Python, TypeScript/JavaScript, Go, Kotlin, Ruby, Rust, Scala, Swift, PHP, C#, PowerShell and PL/SQL, with unsafe deserialization, paths, HTML output and redirects where they apply. `general.md` adds authorization on every request and object.
- `powershell.md` and `xml.md` installed no rule at all, only a pointer; they and `plsql.md` now start with the rules that matter most.
- Vue, Svelte, Astro and Razor files, `.mts`/`.cts`, `.pyi`, `Containerfile`, kustomize overlays, `Rakefile`, `*.gemspec` and every `*.sbt` are detected and load their rules. Scripts without an extension are detected by their first line.
- `00-how-to.md`: a file written by a shell command does not load its rules, so read them first; open the full list when reviewing or when the request is about security.
- `--linters`: starter configs for ruff, golangci-lint, RuboCop, ESLint, PHPStan, PMD and detekt with the checks that match the rules, where a project has none.
- `bench/`: a benchmark anyone can run, with tasks that need security nobody asks for. It records which rules loaded. First result, in `docs/security-benchmark.md`: no difference with or without the rules, at about twice the cost; none with or without the hooks of hook-n-hooks either.
- Tests: every rule file is well formed, every name the installer uses exists, and the names Relay depends on stay. CI has time limits, and a release runs the tests first.

### Changed

- README and `docs/compact-benchmark.md` say what the benchmark shows and what it does not: against no rules the gain is within chance (p = 0.45) and the cost is about double.
- `fresh.md`, `deno.md`, `hono.md` and `react.md` say when they don't apply. `fresh.md` no longer loads for `main.ts`, `dev.ts` and `vite.config.ts`.
- `--update` is described as what it does: it pulls the newest commit, released or not.

### Fixed

- The pointer to a full list was an absolute path of the machine that installed it, useless to anyone else once committed. It is now relative to `.claude`.
- `CLAUDE_CONFIG_DIR` is honoured for `--user-scope` and the list of installs.
- Projects whose code is only under `bin/`, `build/` or a similar folder were "nothing recognizable". Files that git tracks there now count.
- Installing a project dropped from the list of installs any other whose path ended the same.
- The full list of a rule that the package dropped stayed in `.claude/good-practices-full/`; it now goes to the backup.
- The `--user-scope` warning about project copies broke paths with spaces.

## [0.14.0] - 2026-12-22

### Added

- `workflow.md`: check what another agent or a review bot says instead of obeying it, and fix only the review findings that affect correctness or the request. Opus 5.6 can stop at an objection that is not valid.
- `workflow.md`: run the tests for the change, then the full suite once, with no limit for risky changes. Opus 5.6 repeats checks more than 5.5.
- `docs/opus-5-6.md`: what changed in Opus 5.6, which effort fits which task, and a pilot of low against medium under `/goal`.

## [0.13.0] - 2026-12-22

### Added

- `--org <name> <path>`: starts an organization standards block (`<!-- good-practices:org-standards name="..." -->`) in `<path>/CLAUDE.md`, where `<path>` holds the organization's repositories without being one, so the block is never committed. It refuses a path inside a git repository and leaves an existing block, and its requirements, as they are.
- `workflow.md`: a check that fails for a reason shared by every repository of the organization (a CI step, a deploy policy, a platform limit) goes into the organization standards block with its source, never into a repository file or a commit.
- `00-how-to.md`: organization standards apply to every repository under them and win over a rule here.
- `--check-update` compares the content of the installed rules with the package, and the clone with the repository's default branch. Before, it compared only version numbers and said "up to date" while unreleased changes were missing.
- `workflow.md`: bring a pull request up to date with its base and run the checks on that commit before merging; with several waiting, one at a time.

### Fixed

- An install replaced a rule you had edited without a word. It now keeps checksums of what it wrote (`.sums`), backs an edited file up first and says so. The first refresh of an older install has no checksums and backs up every file it changes.
- The "N more rules" pointer of an installed rule named the file in this package, so it broke when the package was moved or deleted. Each install now copies the full lists it points to into `.claude/good-practices-full/` (outside `.claude/rules`, so they never load by themselves) and points there.

## [0.12.0] - 2026-12-15

### Added

- `--user-scope` warns when the current folder or a registered project also has the rules installed, since Claude would load each rule twice (the reverse warning already existed).
- `00-how-to.md`: when a rule contradicts the project's lint config or its `CLAUDE.md`/`AGENTS.md`, follow the project and say so in one line.
- `typescript.md`: do not write `any` (`@typescript-eslint/no-explicit-any`, `deno lint`).
- `workflow.md`: check every state a screen change touches, each one seen, and say so when a state is behind a login; set the worker's model explicitly on every delegation.

### Changed

- `angular.md` no longer loads for `*.service.ts`, `*.guard.ts` and `*.resolver.ts`: in a sample of transcripts it fired mostly on non-Angular TypeScript backends (100 loads, 1 of them Angular). Its rules concern components, directives, pipes and templates, so nothing Angular-specific loses coverage.
- `typescript.md`: the two `void` lines now agree. Where the project's ESLint enables `@typescript-eslint/no-floating-promises`, `void promise()` is the accepted marker; otherwise use `.catch(...)`.

## [0.11.0] - 2026-12-10

### Added

- `--all-projects`: reinstall every project the package installed into, with the options each used
  (`--all`, `--user-scope`). Combine with `--update` to pull and refresh everything at once. Each
  install records itself in `~/.claude/good-practices-projects`.

## [0.10.1] - 2026-12-10

### Fixed

- `--check-update` run from the package folder stopped with "the target is this package itself". It now shows the package and the latest release, and says to pass a project path or `--user-scope`.

### Added

- CI (`.github/workflows/ci.yml`): shellcheck, and `tests/run.sh` on Linux, macOS and Windows (Git Bash) for every pull request. The tests cover install, dry run, multi-repo detection, backups, retired rules, `--check-update` and `--update` against a local remote.

## [0.10.0] - 2026-12-10

### Added

- `--check-update [path]`: shows this package's version, the latest release on GitHub and the version of the rules installed in the project (or `~/.claude` with `--user-scope`). Writes nothing.
- `--update`: fast-forwards the clone to the latest release and runs the install with the other options, so `good-practices --update .` updates the package and the project in one step.
- `--version`, a `VERSION` file, and `.claude/rules/good-practices/.version` written by every install.
- A release workflow: every `vX.Y.Z` tag publishes its GitHub release with the `CHANGELOG.md` section as notes and the package as a `.tar.gz`. It fails if `VERSION` and the tag disagree.

## [0.9.0] - 2026-12-10

### Added

- `workflow.md`: read the project's convention files (`CONVENTIONS.md`, `CONTRIBUTING.md`, `AGENTS.md`) and test each convention a change touches at its edge.
- `workflow.md`: for money, round the amount the rule is about (the discount, the tax), then add or subtract it; test an exact half against the project's rounding mode. In a coupon task with half-up rounding, the exact-half failure went from 4 of 12 runs to 0 of 12 (Sonnet and Haiku, 6 runs each); the other 8 benchmark tasks still pass.

## [0.8.1] - 2026-12-10

### Added

- Sonnet and Haiku results in `docs/compact-benchmark.md`, with two tasks whose traps only the full lists cover. Compact matched full on both models and avoided every trap, so the single compact install stays.

## [0.8.0] - 2026-12-10

### Removed

- `--full` and the full install. The compact install is now the only one: each file's top rules plus a pointer to its full list in the package. The benchmark in `docs/compact-benchmark.md` found no advantage in copying the long lists into every project, only 17% more cost, so keeping two modes had no practical reason. The full lists stay in `rules/` as the single source the installed files are generated from and point to. `--compact` is still accepted and changes nothing.

## [0.7.0] - 2026-12-10

### Changed

- Compact is now the default: each file is installed with its top rules and a pointer to the full list in the package, without the "More rules to follow" list. `--full` installs the full files as before; `--compact` is still accepted. Re-running the installer converts an existing full install. In a 162-run benchmark the compact files passed the same hidden tests as the full ones (244/246) at 17% less cost, and lost on none of the nine tasks.

### Added

- `docs/compact-benchmark.md`: full against compact rules, alone and together with the ponytail plugin, on nine small Python and TypeScript tasks including three front-end screens with a design system. Compact rules with ponytail passed the most hidden tests (245/246) at USD 0.304 per run, less than either form of the rules alone; every configuration kept to the design system, even with no guide and no example screen.

## [0.6.0] - 2026-12-08

### Added

- `workflow.md`: a "Context and compacting" section. When the context tool advises compacting, compact at the next seam (after dispatching an agent, a commit or a report) and never skip it by guessing how many turns remain; a pending question or a running agent is no reason to wait. Before compacting, keep the user's standing rules in their words, open questions, running agents and what is done and left. It comes from a session that skipped the advice at 68% of context because a question was pending, then grew to 295k tokens while the user kept stacking requests.

## [0.5.0] - 2026-12-08

### Added

- `workflow.md`: when a check fails for a reason no file states, write it into the project's instructions as a requirement ("a change must ..."), and never record a lesson about unmerged code. A new "When delegating" section: when to delegate and how many workers (do it yourself when small, dependent or ambiguous; one worker per independent part, with a precise brief), then start with the cheapest model and effort, escalate on evidence from a failed check, hand over requirements and judge by facts, and use one careful review. These come from measured runs: a policy written as a note was ignored 0/6 times by a cheap model and met 6/6 times as a requirement; a second blind reviewer caught nothing the first did not, at about 60% more cost; a stronger model starting cold failed the same unstated-policy tasks. `README.md`: a section on when skills and subagents pay, and a subsection on the model and effort of the main session. `docs/main-session-benchmark.md`: the shortened result of a 90-run benchmark of six main-session configurations (model, effort, delegation, advisor) on small tasks: delegating cost more and took longer than working alone with no measurable quality gain, a higher orchestrator effort changed no outcome, and changing effort mid-session kept the prompt cache while changing the model re-wrote most of it.

### Changed

- `workflow.md`, "When delegating": the first bullet now makes doing the work yourself the default, because on small tasks delegation cost more (measured).

## [0.4.0] - 2026-12-07

### Added

- `workflow.md`, always loaded: how to work on a task. Read the code first, no unrequested specs or plans, one commit per request with the reason in its body, and work out from the kind of request which validations it needs (UI, concurrency, data, inputs, performance) without waiting for the user to list them. The only file whose rules come from no linter.

## [0.3.0] - 2026-12-07

### Added

- Java: close custom resources on every path (critical), from the latest rule review.
- `--compact`: install each file's top rules only, with a pointer to the full list in the package, for setups where a linter already runs on every edit.

## [0.2.4] - 2026-11-05

### Changed
- README, CHANGELOG and shell rules describe rule sources generically instead of naming a vendor.

## [0.2.3] - 2026-11-05

### Changed
- Swift rules mark which SwiftLint rules are opt-in or analyzer-only, checked against the SwiftLint source.

## [0.2.2] - 2026-11-04

### Changed
- Shell, Go and Angular rules now name the linter rule that checks each one (ShellCheck, go vet, staticcheck, revive, angular-eslint).

### Removed
- Go and Angular bullets that no linter checks: `-er` interface names, inlining `if` short statements, nested anonymous structs, committing `go.sum`, AES-GCM advice, `bypassSecurityTrust*` advice.

## [0.2.1] - 2026-11-04

### Fixed
- Rules added in 0.2.0 were partly written from opinion, and some "More rules to follow" titles did not match
  any real analyzer rule. Every rule now maps to a named analyzer or linter:
  - Kotlin, C#/VB.NET, Ruby, Scala, Rust, React, Terraform and Kubernetes: rule lists generated from
    static-analysis rule metadata (exact titles, default profile, severity), and top rules
    trimmed to the ones that match.
  - Swift: SwiftLint. GitHub Actions: zizmor and actionlint. Deno and Fresh: `deno lint`. Hono: the
    hono-dev plugin's 36 rules.
  - Bullets added in 0.2.0 to shell, Go, Angular and the TypeScript/Python test rules: kept only where
    ShellCheck, `go vet`/staticcheck, angular-eslint, eslint-plugin-jest/vitest/testing-library or ruff `PT`
    has the rule.

### Removed
- `compose.md`, `kotlin-tests.md` and `go-tests.md`: no public analyzer rules to base them on.

### Added
- README section on where the rules come from; `00-how-to.md` says not to add rules no tool checks.

## [0.2.0] - 2026-11-04

### Added
- New rule files: Kotlin (with Android/Compose and coroutines) and Kotlin tests, C#/VB.NET (async,
  ASP.NET Core, .NET Framework) and C# tests, Ruby/Rails, Rust, Swift/SwiftUI, Scala, React/Next.js,
  Go tests, Terraform, Kubernetes/Helm, Docker Compose, GitHub Actions, Deno, Fresh and Hono.
- Installer reads `deno.json`, `package.json` and `import_map.json` to detect Deno, Fresh and Hono.
- Installer detects `.kt`, `.cs`, `.vb`, `.rb`, `.rs`, `.swift`, `.scala`, `.tf`, `.tsx`/`.jsx` (React),
  Compose files, GitHub workflows and Kubernetes manifests.
- Shell: `set -euo pipefail`, quoting, `mktemp`/`trap`, safe `rm`, ShellCheck.
- Go: error wrapping with `%w` and `errors.Is/As`, goroutine and channel ownership, HTTP timeouts.
- Angular: OnPush, signals, unsubscribing, control flow with `track`, typed forms.
- TypeScript and Python tests: async assertions, fake timers, focused tests, Testing Library, parametrize,
  `tmp_path`, `pytest.approx`, mocking where the name is looked up.

### Changed
- Kotlin files used to get only `general.md`; they now get `kotlin.md` and `kotlin-tests.md`.

## [0.1.1] - 2026-10-27

### Added
- TypeScript: intersect only meaningful types (`T & null`, `T & any`, `& {}`); promoted from the
  short list to a written rule with the fix.

## [0.1.0] - 2026-10-22

### Added
- 22 Claude Code rules covering TypeScript/JavaScript, Angular, Java, Python, Go, PHP, HTML, CSS,
  Dockerfile, XML, Shell, SQL/PL-SQL and PowerShell, plus secrets and repository hygiene.
- `install.sh`: detects the languages under a folder (several repos at once) and installs only their rules;
  `--user-scope` installs every rule globally; `--dry-run`, `--all`.
- `install.sh --install-cmd`: puts a `good-practices` command on the PATH (macOS/Linux, Windows via Git Bash).
- Safe updates: replaces its own files in place, backs up foreign ones, retires files a newer version drops.

[Unreleased]: https://github.com/Rixmerz/good-practices-rules/compare/v0.17.0...HEAD
[0.17.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.17.0
[0.16.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.16.0
[0.15.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.15.0
[0.14.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.14.0
[0.13.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.13.0
[0.12.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.12.0
[0.11.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.11.0
[0.10.1]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.10.1
[0.10.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.10.0
[0.9.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.9.0
[0.8.1]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.8.1
[0.8.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.8.0
[0.7.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.7.0
[0.6.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.6.0
[0.5.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.5.0
[0.4.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.4.0
[0.3.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.3.0
[0.2.4]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.2.4
[0.2.3]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.2.3
[0.2.2]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.2.2
[0.2.1]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.2.1
[0.2.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.2.0
[0.1.1]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.1.1
[0.1.0]: https://github.com/Rixmerz/good-practices-rules/releases/tag/v0.1.0
