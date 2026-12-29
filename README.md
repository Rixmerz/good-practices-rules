# good-practices-rules

Good-practice rules for [Claude Code](https://code.claude.com), installed only for the languages a project actually uses. Claude reads them while it writes code, to keep common bugs, security holes and maintainability problems out of a commit. They are instructions, not a check: keep your linters, tests and security scanner running.

- **2,000+ rules** across 28 technologies. The ones that matter most are written as concrete instructions with the right way to do it; the rest are listed by their analyzer title, in a file Claude opens when it needs it.
- **Per language and on demand**: each rule file has a `paths:` frontmatter, so it enters Claude's context only when Claude reads or edits a file of that language with its own tools. A file written by a shell command (`sed -i`, a heredoc, a script) does not load its rules; `00-how-to.md` tells Claude to read them first in that case, and [hook-n-hooks](https://github.com/Rixmerz/hook-n-hooks) can hand them over.
- **Multi-repo aware**: point it at a folder that holds several repos of one project and it installs the rules for all of them.

## Where the rules come from

The rules come from analyzers and linters, not from personal opinion. The top of each file rewrites the most important ones as instructions with the right way to do it, and "More rules to follow" lists the rest by their official title. Many of the rewritten ones name the tool's rule or its CWE; those that don't yet were drawn from the same sources.

| Rules | Source |
| --- | --- |
| Java, Python, TypeScript/JavaScript, React, CSS, HTML, XML, PHP, Go, Kotlin, C#/VB.NET, Ruby, Scala, Rust, PL/SQL, Docker, Terraform, Kubernetes | Rule metadata of established static-analysis engines (default quality profiles) |
| Swift | SwiftLint |
| GitHub Actions | zizmor and actionlint |
| Deno, Fresh | `deno lint` |
| TypeScript `any` and floating promises | typescript-eslint (`no-explicit-any`, `no-floating-promises`) |
| Hono | the hono-dev plugin's lint rules |
| Injection and other security rules in the part that loads | CodeQL, ruff `S` (bandit), gosec, Brakeman, RuboCop, Find Security Bugs; CWE number where no rule id was confirmed |
| SQL migrations | squawk (Postgres) |
| Shell · Angular · test files | ShellCheck · angular-eslint · eslint-plugin-jest/vitest/testing-library, ruff `PT`, `go vet`/staticcheck |

A new rule needs a source from this table, or a new row for its tool. Practices that no tool checks don't belong here.

The one exception is `workflow.md`: a short, always-loaded file on how to work (read before editing, no unrequested specs, working out which validations a request needs without being told, turning an unstated reason for a failed check into a requirement, and how to delegate). No tool can check those, so they are kept to one file and not mixed with the sourced rules.

## Skills and subagents: when they pay

These rules prefer hook-delivered facts and short always-loaded rules; skills and subagents cover the rest. This is judgment from use, except where a measurement is named.

**A skill is worth it when**

- it carries what the model can't know: a tool with traps, a platform's CLI or API, a procedure specific to your project;
- it ships a script the model can run (the script is the value);
- the procedure is long and rarely needed, so on-demand loading is cheaper.

**A skill is not worth it when**

- it teaches a method or attitude the model already has (generic TDD, "think like a senior engineer") or a persona;
- it must hold every time: the model decides whether to open a skill; use a hook or a rule;
- it comes in a large collection installed whole: each skill adds its description to every session. If deleting one changes nothing, it was not needed; measure each source's context cost and what goes uncalled.

**A subagent is worth it when**

- the parts are independent and can run at once;
- a broad read is needed and only its conclusion matters;
- a review must not start from your reasoning (give it the code, not your conclusion);
- a well-specified mechanical task fits a cheaper model.

**A subagent is not worth it when**

- the change is small, its parts depend on each other, or the request is ambiguous: a handoff loses context twice;
- it fills a standing role (planner, second reviewer): in measured runs a second blind reviewer found nothing new at about 60% more cost;
- it sends a stronger model in cold to make up for missing requirements: in measured runs it failed the same unstated-policy tasks as a cheap one, which passed 6/6 once the policy was a requirement.
- the task is small. A benchmark of 90 runs on tasks of 4-6 files ([details](docs/main-session-benchmark.md)) found that delegating to cheaper workers cost more and took longer than the same model working alone, with no measurable quality gain: mean USD 0.451 and 72 s median (stronger model, medium effort, delegating) against 0.426 and 56 s alone, about 24% of the cost going to the workers. Raising the orchestrator's effort from medium to high added 21% cost and 27% time (0.545 against 0.451) and changed no outcome.

Use a generic worker with a precise brief (goal, files to read, out of scope, how the result is checked), one per independent part, on the cheapest model and effort that can do it.

**Where to put something, in order**

1. A checkable fact: a hook.
2. An always-true requirement: an always-loaded rule.
3. A long, occasional procedure: a skill.
4. Work that needs its own context: a subagent.

### Model and effort for the main session

For small tasks, let one main agent work alone. In that benchmark both of these passed every hidden test (12/12):

- the cheaper model at high effort when cost matters: mean USD 0.211 per run, the lowest;
- the stronger model at low effort when speed matters: 38 s median, the fastest.

Changing the effort in the middle of a session kept the prompt cache intact (100% of the context read from cache, 63-71 tokens written). Changing the model re-wrote 83-84% of it (about 70,000 tokens; the turn cost USD 0.57 instead of 0.01). So change effort freely, not the model. Large or parallel work was not measured.

For Opus 5.6, [docs/opus-5-6.md](docs/opus-5-6.md) says what changed, which effort fits which task, and what a small pilot of low against medium under `/goal` found.

Short form the model loads: "When delegating" in `rules/workflow.md`.

## Install

```bash
git clone https://github.com/Rixmerz/good-practices-rules.git
cd good-practices-rules
./install.sh --install-cmd      # once: puts `good-practices` on the PATH
```

Then, from anywhere:

```bash
good-practices                  # the current directory
good-practices /path/to/project # only the languages found there
good-practices --dry-run /path  # show what it would do
good-practices --all /path      # every rule, regardless of extensions
good-practices --user-scope     # the rules in ~/.claude, for every project
good-practices --frameworks .   # with a global install: add this project's Deno, Fresh or Hono rules
```

Each file is installed with its top rules and a line pointing to its full
"More rules to follow" list, copied to `.claude/good-practices-full/` (outside
`.claude/rules`, so it never loads by itself), which Claude opens only when needed.
In a 162-run benchmark ([details](docs/compact-benchmark.md)) the compact files
passed as many hidden tests as the full ones (244/246) at 17% less cost
(USD 0.352 against 0.424 per run). So there is one install, not two; the old
`--compact` flag is still accepted and changes nothing.

**What the rules cost and what is proven.** In that benchmark a run with the
compact rules cost about twice as much as one without any rules (USD 0.352
against 0.177), and passed 244/246 hidden tests against 241/246. That difference
is too small to tell from chance (Fisher's exact test, p = 0.45). The tasks were
small, only Python and TypeScript, and none was about security. A second
benchmark with four security tasks ([details](docs/security-benchmark.md)) could
not tell them apart either: every run was safe, with and without the rules, and
the rules again cost about twice as much. Whether they pay for themselves on
your code is still open; [`bench/`](bench/README.md) lets you measure it.

| System | Requirement | Where the command goes |
| --- | --- | --- |
| macOS / Linux | bash (macOS's 3.2 works) | `~/.local/bin/good-practices` |
| Windows | Git Bash (Git for Windows, which Claude Code also uses) | `~/bin/good-practices` and `~/bin/good-practices.cmd` for cmd/PowerShell; the installer prints how to add that folder to the Path |

`$GOOD_PRACTICES_BIN` changes where the command goes. The command is a wrapper around this folder's `install.sh`, so `git pull` updates it; run `--install-cmd` again if you move the folder.

### Updates

```bash
good-practices --check-update .   # this package, the latest release and this project's rules
good-practices --update .         # pull the newest version, released or not, then refresh this project
good-practices --update --user-scope
good-practices --update --all-projects   # pull, then refresh every project it installed into
```

Each install writes the package version to `.claude/rules/good-practices/.version`, so `--check-update` can tell when a project's rules are older than the package. It also compares their content, and this clone with the repository's default branch, so changes that have no release yet show up too. It writes nothing; it needs `git` and network access to read the release tags. `--update` pulls the default branch, so it can bring changes that no release has yet; to stay on a release, check out its tag and don't use `--update`. It needs a clean `git clone`; if you downloaded a release archive instead, download the new one from [Releases](https://github.com/Rixmerz/good-practices-rules/releases).

Each install also records its folder and options in `~/.claude/good-practices-projects`. When `CLAUDE_CONFIG_DIR` is set, that folder takes the place of `~/.claude` everywhere, as in Claude Code. `--all-projects` reinstalls every one of them with its own options (`--all`, `--user-scope`, `--frameworks`), and skips folders that are gone or no longer have the rules. Add `--dry-run` to see what it would do.

An install replaces its own files. It keeps their checksums in `.sums`, and when you edited one it says so and copies it to `.claude/good-practices-backup/` first. Keep your own rules in another file, such as `.claude/rules/my-rules.md`: Claude loads it too, and no install touches it.

Every `vX.Y.Z` tag publishes a release by itself (`.github/workflows/release.yml`), with its `CHANGELOG.md` section as notes and the package as a `.tar.gz`.

## What it installs

It walks the folder recursively (skipping `node_modules`, `.git`, `dist`, `.venv`, `vendor`…; in `bin`, `build`, `out`, `target`, `env` and `obj` it reads only the files git tracks), collects the file extensions and copies the matching rules into `.claude/rules/good-practices/`:

```text
my-project/
├── .claude/
│   └── rules/
│       └── good-practices/
│           ├── 00-how-to.md      always loaded
│           ├── secrets.md        always loaded
│           ├── repo.md           always loaded
│           ├── workflow.md       always loaded
│           ├── general.md        any code file
│           ├── java.md           **/*.java
│           ├── python.md         **/*.{py,pyi}
│           └── typescript.md     **/*.{ts,tsx,js,jsx,mjs,cjs,...}
├── api-java/
├── api-python/
└── web-angular/
```

| Extensions found | Rules |
| --- | --- |
| `ts js mjs cjs mts cts` | typescript, typescript-style, typescript-tests, general |
| `tsx jsx` | the above + react |
| `angular.json` or `*.component.ts` | the above + angular, html, css |
| `vue svelte astro` | html, css, typescript, typescript-style, general |
| `java` | java, java-style, java-tests, general |
| `py pyi` | python, python-tests, general |
| `go` | go, general |
| `kt kts` | kotlin, general |
| `cs vb csproj` · `razor cshtml` | csharp, csharp-tests, general · csharp, html, general |
| `php` · `rb` · `rs` · `swift` · `scala` | php · ruby · rust · swift · scala, general |
| `html` · `css scss sass less` · `xml` | html · css · xml |
| `sh bash zsh`, or a script without an extension (by its first line) | shell, or the rules of its interpreter |
| `sql` · `pks pkb…`, or `.sql` with Oracle syntax · `ps1` | sql · sql, plsql · powershell |
| `Dockerfile*`, `Containerfile*` | docker |
| `tf tfvars hcl` | terraform |
| `deno.json` · `@fresh/core` or `$fresh/` · `hono` in `deno.json`/`package.json` | deno · fresh, deno, react · hono |
| `.github/workflows/*.yml`, `action.yml` | github-actions |
| YAML under `k8s/`, `kubernetes/`, `manifests/`, `charts/`, `helm/`, `overlays/`; `kustomization.yaml`, `Chart.yaml` | kubernetes |

`secrets`, `repo`, `workflow` and `00-how-to` are always installed and always loaded (about 11 KB). Open Claude Code in the folder you installed into, so the rules cover every repo inside it.

## Linter configs

A rule asks Claude; a linter makes sure. `good-practices --linters .` writes a starter config for Python (ruff), Go (golangci-lint v2), Ruby (RuboCop), TypeScript and JavaScript (ESLint), PHP (PHPStan), Java (PMD 7) and Kotlin (detekt), with the checks that match these rules, such as SQL and command injection, unsafe deserialization, dates without a time zone and floating promises. They cover a small part of the rules: matched by hand and by title, about 26 of the 188 marked **critical** in the full lists of those languages (8 of 16 for PHP, 11 of 76 for Python, 2 of 25 for Kotlin). And they catch the common forms, not every one: gosec, for example, misses a concatenated query inside a `return`, PMD does not look for injection at all, and several detekt rules only work when detekt knows the types (its Gradle type resolution tasks, or `--classpath`). The command leaves an existing config alone, installs no linter, and never touches the file again. Run the linter in CI. Other languages have no starter config yet.

## Organization standards

Some requirements belong to no repository and no linter: a CI step that rejects a config file, a deploy policy, a platform limit. They apply to every repository of the organization and are learned when a check fails. Keep them in one block in the `CLAUDE.md` of the folder that holds the repositories:

```bash
good-practices --org acme ~/work      # ~/work holds the repositories; it is not one itself
```

```text
~/work/
├── CLAUDE.md          <!-- good-practices:org-standards name="acme" --> ... loads in every repo below
├── api-orders/        (git repository)
└── web-shop/          (git repository)
```

Claude Code loads a `CLAUDE.md` from every folder above the one it opens, so the block reaches every repository under `~/work` and is never committed to any of them. `workflow.md` tells Claude to add a requirement there, ending with the check that enforces it, when a check fails for an organization-wide reason, and to ask before starting a block that does not exist yet. `--org` refuses a path inside a git repository and leaves an existing block as it is.

## Global or per project

`--user-scope` puts the rules in `~/.claude/rules/good-practices/`. Each language rule still loads only when Claude touches that language. A per-project install makes sense when you want to commit the rules for the whole team. Pick one: with both, Claude loads each rule twice (the installer warns about it).

`deno.md`, `fresh.md` and `hono.md` are never global. Claude Code chooses a rule by file name alone, and a framework can't be told apart that way: there they would load in an Angular project too. A per-project install adds them where a manifest names the framework. With a global install, run `good-practices --frameworks` in those projects: it adds only these files, so nothing loads twice.

## Updating

Run it again. It never deletes anything and never leaves two versions of a rule side by side:

| Case | What it does |
| --- | --- |
| New language in the folder | Adds only its files |
| A file it installed before | Replaces it in place |
| A foreign file with the same name | Backs it up into `.claude/good-practices-backup/<date>/`, then replaces it |
| A file of its own that a newer version renamed or removed | Moves it into the backup folder |
| Any other foreign file in the folder | Leaves it and warns that it may repeat rules |

Don't edit the installed copies: the next run replaces them. Change `rules/` in your fork instead.

## What the rules look like

```markdown
---
paths:
  - "**/*.java"
---
# Java good practices: design, Spring, errors and security

## Top five
- **Use constructor injection**, never `@Autowired` on a field. Make the fields `private final`.
- **Never throw generic `Exception`, `RuntimeException` or `Throwable`**. Throw a specific one.
- **Don't evaluate log arguments eagerly**: write `log.debug("id {}", id)`, not `log.debug("id " + id)`.
...
## More rules to follow
- Resources should be closed
...
```

A file that applies only to some of the files its `paths:` match, like the ones for a framework, starts with "Only for …" and adds `priority: 80` after `paths:`. [hook-n-hooks](https://github.com/Rixmerz/hook-n-hooks) hands over the lowest number first when a shell command writes a file and there is little room; without the field it is 50. Claude Code ignores it.

## License

[MIT](LICENSE)
