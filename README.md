# good-practices-rules

Good-practice rules for [Claude Code](https://code.claude.com), installed only for the languages a project actually uses. Claude reads them while it writes code, so common bugs, security holes and maintainability problems never make it into a commit.

- **2,000+ rules** across 27 technologies, written as concrete instructions with the right way to do it.
- **Per language and on demand**: each rule file has a `paths:` frontmatter, so it enters Claude's context only when Claude reads or edits a file of that language.
- **Multi-repo aware**: point it at a folder that holds several repos of one project and it installs the rules for all of them.

## Where the rules come from

Every rule maps to a rule of a named analyzer or linter; none is personal opinion. The top of each file rewrites the most important ones as instructions with the right way to do it, and "More rules to follow" lists the rest by their official title.

| Rules | Source |
| --- | --- |
| Java, Python, TypeScript/JavaScript, React, CSS, HTML, XML, PHP, Go, Kotlin, C#/VB.NET, Ruby, Scala, Rust, PL/SQL, Docker, Terraform, Kubernetes | Rule metadata of established static-analysis engines (default quality profiles) |
| Swift | SwiftLint |
| GitHub Actions | zizmor and actionlint |
| Deno, Fresh | `deno lint` |
| Hono | the hono-dev plugin's lint rules |
| Shell · Angular · test files | ShellCheck · angular-eslint · eslint-plugin-jest/vitest/testing-library, ruff `PT`, `go vet`/staticcheck |

A new rule needs a source from this table, or a new row for its tool. Practices that no tool checks don't belong here.

The one exception is `workflow.md`: a short, always-loaded file on how to work (read before editing, no unrequested specs, working out which validations a request needs without being told, turning an unstated reason for a failed check into a requirement, and how to delegate). No tool can check those, so they are kept to one file and not mixed with the sourced rules.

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
good-practices --user-scope     # every rule in ~/.claude, for every project
good-practices --compact /path  # top rules only, with a pointer to each full list
```

`--compact` drops each file's "More rules to follow" list and leaves a line
pointing to the full file in this package. Use it where a linter or analyzer
already runs on every edit (for example through hook-n-hooks): the long lists
cost context every time a file of that language is touched, and the linter
reports those rules anyway.

| System | Requirement | Where the command goes |
| --- | --- | --- |
| macOS / Linux | bash (macOS's 3.2 works) | `~/.local/bin/good-practices` |
| Windows | Git Bash (Git for Windows, which Claude Code also uses) | `~/bin/good-practices` and `~/bin/good-practices.cmd` for cmd/PowerShell; the installer prints how to add that folder to the Path |

`$GOOD_PRACTICES_BIN` changes where the command goes. The command is a wrapper around this folder's `install.sh`, so `git pull` updates it; run `--install-cmd` again if you move the folder.

## What it installs

It walks the folder recursively (skipping `node_modules`, `.git`, `dist`, `build`, `target`, `.venv`, `vendor`…), collects the file extensions and copies the matching rules into `.claude/rules/good-practices/`:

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
│           ├── python.md         **/*.py
│           └── typescript.md     **/*.{ts,tsx,js,jsx,mjs,cjs}
├── api-java/
├── api-python/
└── web-angular/
```

| Extensions found | Rules |
| --- | --- |
| `ts js mjs cjs` | typescript, typescript-style, typescript-tests, general |
| `tsx jsx` | the above + react |
| `angular.json` or `*.component.ts` | the above + angular, html, css |
| `java` | java, java-style, java-tests, general |
| `py` | python, python-tests, general |
| `go` | go, general |
| `kt kts` | kotlin, general |
| `cs vb csproj` | csharp, csharp-tests, general |
| `php` · `rb` · `rs` · `swift` · `scala` | php · ruby · rust · swift · scala, general |
| `html` · `css scss sass less` · `xml` | html · css · xml |
| `sh bash zsh` · `sql pks pkb…` · `ps1` | shell · plsql · powershell |
| `Dockerfile*` | docker |
| `tf tfvars hcl` | terraform |
| `deno.json` · `@fresh/core` or `$fresh/` · `hono` in `deno.json`/`package.json` | deno · fresh, deno, react · hono |
| `.github/workflows/*.yml`, `action.yml` | github-actions |
| YAML under `k8s/`, `kubernetes/`, `manifests/`, `charts/`, `helm/`; `kustomization.yaml`, `Chart.yaml` | kubernetes |

`secrets`, `repo`, `workflow` and `00-how-to` are always installed and always loaded (about 8 KB). Open Claude Code in the folder you installed into, so the rules cover every repo inside it.

## Global or per project

`--user-scope` puts every rule in `~/.claude/rules/good-practices/`. Each language rule still loads only when Claude touches that language. A per-project install makes sense when you want to commit the rules for the whole team. Pick one: with both, Claude loads each rule twice (the installer warns about it).

`deno.md` and `hono.md` match every TypeScript file, because a framework can't be told apart by file name. A per-project install adds them only where the manifest names Deno or Hono; with `--user-scope` they load in every TypeScript project.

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

## License

[MIT](LICENSE)
