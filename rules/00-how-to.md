<!-- Installed by good-practices-rules. Edit the package, not this copy: the next install replaces it. -->
# Good practices: how to use these rules

The files in this folder load by file type (their `paths:` frontmatter); `secrets.md`, `repo.md` and `workflow.md` load always. Apply them to every line you write or touch, not only to new files.

**They load when you read a file with your own tools, not when a shell command writes one.** So before you create a file, or change one with `sed`, a heredoc or a script, read the rule files here for its type first, unless they are already in your context. Do the same for a script without an extension (`bin/deploy`): no `paths:` matches it, so read the file for its interpreter (`shell.md`, `python.md`...).

- If a rule here contradicts the project's lint config or its `CLAUDE.md`/`AGENTS.md`, follow the project and say so in one line.
- Organization standards (a block marked `good-practices:org-standards` in a `CLAUDE.md` above the repository) apply to every repository under it; when one contradicts a rule here, follow the organization standard.
- Fix the cause, never silence a linter or analyzer warning without a one-line reason next to it.
- Rules marked **critical** break builds or production: never leave one for later.
- Each language file holds the rules that matter most and ends with the path of its full list. Open that list when you review, or when the request is about security, not for every change: it is long, and the rules that matter most are already here.
- If you find a secret already committed, it must be revoked and rotated, because deleting it leaves it in git history. Tell the user; don't just replace it.
- The rules here come from analyzers and linters, except `workflow.md`. Don't add a rule that no tool checks; propose it to the user instead.
- When reviewing code against these rules, report findings by file and say that you checked by reading, not with a tool.
