#!/usr/bin/env bash
# Tests for install.sh. Run: bash tests/run.sh   (needs bash and git; no network)
set -euo pipefail

PKG="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL="$PKG/install.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
# A fake HOME: installs record themselves in ~/.claude, which must not be the real one. Git's own variable
# would send `git config --global` past it, to the real file.
export HOME="$WORK/home"
unset CLAUDE_CONFIG_DIR GIT_CONFIG_GLOBAL
mkdir -p "$HOME"
PASSED=0
FAILED=0

ok() { PASSED=$((PASSED + 1)); echo "ok   $1"; }
ko() {
  FAILED=$((FAILED + 1))
  echo "FAIL $1"
  local line
  while IFS= read -r line; do echo "     $line"; done <<<"$2"
}
# check NAME OUTPUT PATTERN: OUTPUT must match the extended regex PATTERN.
check() { if grep -Eq -- "$3" <<<"$2"; then ok "$1"; else ko "$1" "$2"; fi; }
project() { local d="$WORK/$1"; mkdir -p "$d"; shift; local f; for f in "$@"; do mkdir -p "$d/$(dirname "$f")"; touch "$d/$f"; done; echo "$d"; }
# Every name in a folder, hidden ones included, in a fixed order.
names() { (cd "$1" && find . -mindepth 1 -maxdepth 1 | sed 's|^\./||' | LC_ALL=C sort | tr '\n' ' '); }
rules() {
  local f
  for f in "$1"/.claude/rules/good-practices/*; do
    [[ -e "$f" ]] && printf '%s ' "${f##*/}"
  done
  return 0
}

ver="$(tr -d '[:space:]' <"$PKG/VERSION")"
check "--version prints VERSION" "$(bash "$INSTALL" --version)" "^$ver\$"

p="$(project py app/main.py)"
out="$(bash "$INSTALL" "$p")"
check "install finds python" "$out" "found  : py"
check "installs python and the common rules" "$(rules "$p")" "00-how-to.md .*python.md.*secrets.md.*workflow.md"
check "writes .version" "$(cat "$p/.claude/rules/good-practices/.version")" "^$ver\$"
check "installed files are compact" "$(cat "$p/.claude/rules/good-practices/python.md")" "more rules, by their analyzer title: \.claude/good-practices-full/python.md \(in the .claude folder that holds this file\)\$"
check "installed files name no folder of this machine" "$(grep -rlF "$WORK" "$p/.claude/rules" | wc -l | tr -d ' ')" "^0\$"
check "the full list is copied beside the rules" "$(cat "$p/.claude/good-practices-full/python.md")" "^## More rules to follow"
check "full lists stay outside .claude/rules" "$(find "$p/.claude/rules/good-practices" -name '*full*' | wc -l | tr -d ' ')" "^0\$"
check "rules without a long list get no full copy" "$(ls "$p/.claude/good-practices-full")" "^python.md\$"
check "a second run changes nothing" "$(bash "$INSTALL" "$p")" "new: 0, updated: 0,"

p="$(project dry main.go)"
bash "$INSTALL" --dry-run "$p" >/dev/null
check "--dry-run writes nothing" "$(rules "$p")<end>" "^<end>\$"

p="$(project multi api/x.java web/src/app.component.ts deploy/Dockerfile .github/workflows/ci.yml)"
bash "$INSTALL" "$p" >/dev/null
check "finds every repo, Angular, Docker and Actions" "$(rules "$p")" "angular.md .*docker.md .*github-actions.md .*java.md"

p="$(project foreign a.py)"
mkdir -p "$p/.claude/rules/good-practices"
echo "mine" >"$p/.claude/rules/good-practices/python.md"
out="$(bash "$INSTALL" "$p")"
check "backs up a foreign file before replacing it" "$out" "not from this package; backed up"
check "the backup holds the foreign file" "$(cat "$p"/.claude/good-practices-backup/*/python.md)" "^mine\$"

p="$(project retired a.py)"
bash "$INSTALL" "$p" >/dev/null
printf 'old\nInstalled by good-practices-rules\n' >"$p/.claude/rules/good-practices/gone.md"
check "retires a rule the package no longer ships" "$(bash "$INSTALL" "$p")" "gone.md \(no longer in the package"

check "--check-update on a project without rules" "$(bash "$INSTALL" --check-update "$(project empty)")" "project : no rules installed"
p="$(project old a.py)"
bash "$INSTALL" "$p" >/dev/null
echo "0.0.1" >"$p/.claude/rules/good-practices/.version"
check "--check-update flags older rules" "$(bash "$INSTALL" --check-update "$p")" "project : 0.0.1, older than the package"
rm "$p/.claude/rules/good-practices/.version"
check "--check-update flags rules without a version" "$(bash "$INSTALL" --check-update "$p")" "installed before 0.10.0"
p="$(project edits a.py)"
D="$p/.claude/rules/good-practices"
bash "$INSTALL" "$p" >/dev/null
check "--check-update: same content" "$(bash "$INSTALL" --check-update "$p")" "content : same as the package"
echo "- my own rule" >>"$D/workflow.md"
out="$(bash "$INSTALL" --check-update "$p")"
check "--check-update names an edited rule" "$out" "edited  : by hand since the install: workflow.md\."
check "--check-update does not call an edit stale" "$(grep -c 'content :' <<<"$out" || true)" "^0\$"
check "--dry-run announces the backup" "$(bash "$INSTALL" --dry-run "$p")" "workflow.md \(edited since the install; backed up"
check "--dry-run makes no backup" "$(ls "$p/.claude")<end>" "^good-practices-full"
out="$(bash "$INSTALL" "$p")"
check "an edited rule is backed up" "$(tail -1 "$p"/.claude/good-practices-backup/*/workflow.md)" "^- my own rule\$"
check "only the edited rule is backed up" "$(ls "$p"/.claude/good-practices-backup/*/)" "^workflow.md\$"
check "says where to keep your own rules" "$out" "replaced 1 file"
printf 'mine\n' >"$p/.claude/rules/my-rules.md"
check "the next run is quiet" "$(bash "$INSTALL" "$p" | grep -c 'replaced\|backed up' || true)" "^0\$"
check "a rule outside the folder is untouched" "$(cat "$p/.claude/rules/my-rules.md")" "^mine\$"
# An unedited file the package has changed since: updated, no backup.
rm -r "$p/.claude/good-practices-backup"
echo "older text" >>"$D/python.md"
printf 'python.md %s\n' "$(cksum <"$D/python.md")" >"$D/.sums"
check "--check-update sees stale content under the same version" "$(bash "$INSTALL" --check-update "$p")" "differs from the package: python.md\."
check "an outdated rule updates without a backup" "$(bash "$INSTALL" "$p")" "python.md\$"
check "and leaves no backup" "$(ls "$p/.claude")" "^good-practices-full"
if [[ -e "$p/.claude/good-practices-backup" ]]; then ko "no backup folder" "it exists"; else ok "no backup folder"; fi
# A rule whose language left the project keeps its checksum, so a later edit still shows.
rm "$p/a.py"
bash "$INSTALL" "$p" >/dev/null
echo "- edited later" >>"$D/python.md"
bash "$INSTALL" "$p" >/dev/null
touch "$p/a.py"
check "an edit to a rule not refreshed for a while is backed up" "$(bash "$INSTALL" "$p")" "python.md \\(edited since the install"
# Installed before .sums existed.
rm "$D/.sums"
echo "- old edit" >>"$D/workflow.md"
check "without checksums a changed rule is backed up" "$(bash "$INSTALL" "$p")" "workflow.md \(may have your edits; backed up"
check "--check-update works from the package folder" "$(cd "$PKG" && bash "$INSTALL" --check-update)" "this is the package folder"

if (cd "$PKG" && bash "$INSTALL" >/dev/null 2>&1); then ko "refuses to install into the package" "it installed"; else ok "refuses to install into the package"; fi
if bash "$INSTALL" --bogus >/dev/null 2>&1; then ko "rejects an unknown option" "exit 0"; else ok "rejects an unknown option"; fi

# --update: a clone one release behind a remote, both local.
g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }
g -C "$WORK" clone -q "$PKG" up >/dev/null 2>&1
(cd "$WORK/up" && git checkout -q -B main && cp "$INSTALL" install.sh && g add -A && g commit -qm wip --allow-empty)
g clone -q --bare "$WORK/up" "$WORK/remote.git"
g clone -q "$WORK/remote.git" "$WORK/c-old"
(cd "$WORK/up" && echo "9.9.9" >VERSION && g commit -qam bump && g push -q "$WORK/remote.git" HEAD:main)
p="$(project upd a.py)"
check "--update --dry-run does not pull" "$(bash "$WORK/c-old/install.sh" --update --dry-run "$p")" "not pulling"
out="$(bash "$WORK/c-old/install.sh" --update "$p")"
check "--update pulls the new release" "$out" "package : $ver -> 9.9.9"
check "--update then installs" "$(cat "$p/.claude/rules/good-practices/.version")" "^9.9.9\$"
# --check-update against a remote with commits and no new tag.
git config --global "url.$WORK/remote.git.insteadOf" https://github.com/Rixmerz/good-practices-rules.git
(cd "$WORK/up" && g tag "v9.9.9" && g push -q "$WORK/remote.git" v9.9.9)
check "--check-update: clone up to date" "$(bash "$WORK/c-old/install.sh" --check-update "$p")" "latest  : 9.9.9, up to date"
(cd "$WORK/up" && g commit -q --allow-empty -m unreleased && g push -q "$WORK/remote.git" HEAD:main)
check "--check-update sees unreleased commits" "$(bash "$WORK/c-old/install.sh" --check-update "$p")" "newer unreleased changes"
git config --global --unset "url.$WORK/remote.git.insteadOf"
echo "x" >>"$WORK/c-old/README.md"
if bash "$WORK/c-old/install.sh" --update "$p" >/dev/null 2>&1; then ko "--update refuses a dirty clone" "exit 0"; else ok "--update refuses a dirty clone"; fi

# --all-projects: refreshes each recorded install with its own options.
REG="$HOME/.claude/good-practices-projects"
rm -f "$REG"
check "--all-projects with nothing recorded" "$(bash "$INSTALL" --all-projects)" "no installs recorded"
a="$(project allp-a a.py)"
b="$(project allp-b b.go)"
bash "$INSTALL" "$a" >/dev/null
bash "$INSTALL" --all "$b" >/dev/null
bash "$INSTALL" "$a" >/dev/null
check "an install is recorded once" "$(grep -c -F "$a" "$REG")" "^1\$"
check "the options are recorded" "$(grep -F "$b" "$REG")" "--all\$"
rm "$a/.claude/rules/good-practices/python.md"
echo "1.0.0" >"$b/.claude/rules/good-practices/.version"
out="$(bash "$INSTALL" --all-projects --dry-run)"
check "--all-projects --dry-run writes nothing" "$(cat "$b/.claude/rules/good-practices/.version")" "^1.0.0\$"
out="$(bash "$INSTALL" --all-projects)"
check "--all-projects refreshes each project" "$out" "2 refreshed, 0 skipped, 0 failed"
check "--all-projects restores a missing rule" "$(rules "$a")" "python.md"
check "--all-projects keeps --all" "$(rules "$b")" "typescript.md"
rm -r "$b"
check "--all-projects skips a deleted project" "$(bash "$INSTALL" --all-projects)" "1 refreshed, 1 skipped"
if bash "$INSTALL" --all-projects "$a" >/dev/null 2>&1; then ko "--all-projects rejects a path" "exit 0"; else ok "--all-projects rejects a path"; fi

# --user-scope warns when a project (here, the current folder) also has the rules.
p="$(project dup a.py)"
bash "$INSTALL" "$p" >/dev/null
check "--user-scope warns about a project copy" "$(cd "$p" && bash "$INSTALL" --user-scope)" "these projects also have the rules installed.*"
check "--user-scope names the project copy" "$(cd "$p" && bash "$INSTALL" --user-scope)" "$p/.claude/rules/good-practices"
rm -f "$REG"
check "--user-scope is quiet without a project copy" "$(cd "$WORK" && bash "$INSTALL" --user-scope | grep -c 'also have the rules' || true)" "^0\$"

# --org: the organization standards block, outside any repository.
o="$WORK/org"
mkdir -p "$o/repo-a"
g -C "$o/repo-a" init -q
bash "$INSTALL" --org acme --dry-run "$o" >/dev/null
check "--org --dry-run writes nothing" "$(ls "$o")" "^repo-a\$"
check "--org starts the block" "$(bash "$INSTALL" --org acme "$o")" "organization standards for acme"
check "the block is marked with its name" "$(cat "$o/CLAUDE.md")" '^<!-- good-practices:org-standards name="acme" -->$'
check "the block has no requirement yet" "$(sed -n '/org-standards name/,/\/good-practices:org-standards/p' "$o/CLAUDE.md" | grep -c '^- ' || true)" "^0\$"
echo "- A change must keep the build green (source: ci build step)" >>"$o/CLAUDE.md"
check "a second --org leaves the block as is" "$(bash "$INSTALL" --org acme "$o")" "left as is"
check "a second --org keeps the requirements" "$(grep -c 'source: ci build step' "$o/CLAUDE.md")" "^1\$"
printf '# Mine\n' >"$o/repo-a/CLAUDE.md"
if bash "$INSTALL" --org acme "$o/repo-a" >/dev/null 2>&1; then ko "--org refuses a repository" "exit 0"; else ok "--org refuses a repository"; fi
check "--org leaves the repository untouched" "$(cat "$o/repo-a/CLAUDE.md")" "^# Mine\$"
if bash "$INSTALL" --org 'a b' "$o" >/dev/null 2>&1; then ko "--org rejects a bad name" "exit 0"; else ok "--org rejects a bad name"; fi
if bash "$INSTALL" --org acme --user-scope >/dev/null 2>&1; then ko "--org rejects --user-scope" "exit 0"; else ok "--org rejects --user-scope"; fi
p2="$WORK/org2"; mkdir -p "$p2"; printf '# Notes\n' >"$p2/CLAUDE.md"
bash "$INSTALL" --org beta "$p2" >/dev/null
check "--org appends to an existing CLAUDE.md" "$(head -1 "$p2/CLAUDE.md")" "^# Notes\$"

# What the scan sees.
p="$(project bins bin/deploy.sh build/gen.html main.go)"
bash "$INSTALL" "$p" >/dev/null
check "output folders without git are skipped" "$(rules "$p")<end>" "general.md go.md repo.md secrets.md workflow.md <end>\$"
p="$(project bins-git bin/deploy.sh target/out.html main.go)"
printf 'target/\n' >"$p/.gitignore"
printf '#!/usr/bin/env python3\n' >"$p/bin/tool"
g -C "$p" init -q; g -C "$p" add .
bash "$INSTALL" "$p" >/dev/null
check "tracked scripts in bin/ count" "$(rules "$p")" " python.md .*shell.md"
check "ignored build output does not count" "$(rules "$p" | grep -c 'html.md' || true)" "^0\$"
p="$(project build)/bin"
mkdir -p "$p"; touch "$p/x.py"
check "a target named bin is scanned" "$(bash "$INSTALL" --dry-run "$p")" "found  : py"
p="$(project shebang)"
printf '#!/usr/bin/env bash\n' >"$p/deploy"; printf '\0\0binary' >"$p/blob"
check "a script without an extension counts" "$(bash "$INSTALL" "$p" 2>&1)" "found  : sh\$"
p="$(project sql a.sql)"
bash "$INSTALL" "$p" >/dev/null
check "a .sql file gets the SQL rules, not Oracle's" "$(rules "$p")<end>" "secrets.md sql.md workflow.md <end>\$"
echo 'CREATE TABLE t (a VARCHAR2(10));' >"$p/a.sql"
bash "$INSTALL" "$p" >/dev/null
check "Oracle SQL also gets PL/SQL" "$(rules "$p")" "plsql.md .*sql.md"
p="$(project vue src/App.vue)"
bash "$INSTALL" "$p" >/dev/null
check "a Vue component gets HTML, CSS and TypeScript" "$(rules "$p")" "css.md general.md html.md .*typescript.md"

# The registry compares whole paths.
rm -f "$REG"
a="$(project same/x a.py)"
bash "$INSTALL" "$a" >/dev/null
printf '%s\t\n' "/prefix$a" >>"$REG"
bash "$INSTALL" "$a" >/dev/null
check "a path that ends like another is kept" "$(wc -l <"$REG" | tr -d ' ')" "^2\$"

# Several installs at once: each rewrites the registry, and none may drop another's line.
rm -f "$REG"
for i in 1 2 3 4 5 6 7 8; do project "at-once/$i" a.py >/dev/null; done
# With a mkdir that succeeds on a folder that exists, as Ubuntu 26.04's can when two run at once.
mkdir -p "$WORK/loose"
printf '#!/bin/sh\nexec "%s" -p "$@"\n' "$(command -v mkdir)" >"$WORK/loose/mkdir"
chmod +x "$WORK/loose/mkdir"
for i in 1 2 3 4 5 6 7 8; do PATH="$WORK/loose:$PATH" bash "$INSTALL" "$WORK/at-once/$i" >/dev/null & done
wait
check "installs at the same time are all recorded" "$(grep -c "at-once/" "$REG")" "^8\$"
check "and leave no lock" "$(names "$(dirname "$REG")" | grep -c lock || true)" "^0\$"
# A lock left by an install that was interrupted.
: >"$REG.lock"
touch -t 202001010000 "$REG.lock"
check "an old lock is taken over" "$(bash "$INSTALL" "$WORK/at-once/1")" "updated: 0"

# An edited full list is backed up like a rule.
p="$(project full-edits a.py)"
bash "$INSTALL" "$p" >/dev/null
echo "- mine" >>"$p/.claude/good-practices-full/python.md"
check "says that an edited full list is replaced" "$(bash "$INSTALL" "$p")" "good-practices-full/python.md \(edited since the install; backed up"
check "and keeps the edit" "$(tail -1 "$p"/.claude/good-practices-backup/*/good-practices-full/python.md)" "^- mine\$"
rm -r "$p/.claude/good-practices-backup"
bash "$INSTALL" "$p" >/dev/null
check "a full list as installed needs no backup" "$(ls -d "$p"/.claude/good-practices-backup 2>/dev/null)<end>" "^<end>\$"

# Full lists of rules the package dropped go to the backup too.
printf 'old\nInstalled by good-practices-rules\n' >"$a/.claude/good-practices-full/gone.md"
check "retires a full list the package no longer ships" "$(bash "$INSTALL" "$a")" "good-practices-full/gone.md \\(no longer"
check "and keeps it in the backup" "$(cat "$a"/.claude/good-practices-backup/*/good-practices-full/gone.md)" "^old\$"

# --user-scope: paths with spaces, and CLAUDE_CONFIG_DIR.
rm -f "$REG"
a="$(project 'with space' a.py)"
bash "$INSTALL" "$a" >/dev/null
check "--user-scope names a project with spaces" "$(cd "$WORK" && bash "$INSTALL" --user-scope)" "^    $a/.claude/rules/good-practices\$"
check "a global rule points into the home folder" "$(cat "$HOME/.claude/rules/good-practices/python.md")" "title: ~/.claude/good-practices-full/python.md\$"

# A rule for one framework matches every TypeScript file: not global, only where a manifest names it.
g="$HOME/.claude/rules/good-practices"
check "a global install leaves the framework rules out" "$(names "$g")" "csharp.md css.md docker.md general.md"
check "and keeps the rules that tell their files by name" "$(names "$g")" "angular.md .*react.md .*typescript.md"
printf 'x\nInstalled by good-practices-rules\n' >"$g/hono.md"
cp "$PKG/rules/hono.md" "$HOME/.claude/good-practices-full/hono.md"
out="$(bash "$INSTALL" --user-scope)"
check "it moves out one an older version installed" "$out" "rules/good-practices/hono.md \\(for one framework"
check "with its full list" "$out" "good-practices-full/hono.md \\(for one framework"
check "and keeps both in the backup" "$(cd "$HOME/.claude/good-practices-backup" && find . -name hono.md | wc -l | tr -d ' ')" "^2\$"
a="$(project hono src/app.ts)"
echo '{"dependencies":{"hono":"^4.0.0"}}' >"$a/package.json"
check "--frameworks does not warn of a double load" "$(bash "$INSTALL" --frameworks "$a" | grep -c warning || true)" "^0\$"
check "--frameworks adds only the framework's rules" "$(rules "$a")<end>" "^hono.md <end>\$"
check "--all-projects refreshes them as they were" "$(bash "$INSTALL" --all-projects; rules "$a")" "^hono.md \$"
check "a second --frameworks changes nothing" "$(bash "$INSTALL" --frameworks "$a")" "new: 0, updated: 0, unchanged: 1"
a="$(project plain-angular angular.json src/x.component.ts)"
echo '{"dependencies":{"@angular/core":"^21.0.0"}}' >"$a/package.json"
check "--frameworks has nothing for Angular" "$(bash "$INSTALL" --frameworks "$a")" "nothing to add"
check "and writes nothing" "$(names "$a")" "^angular.json package.json src \$"
if bash "$INSTALL" --frameworks "$WORK/with space" >/dev/null 2>&1; then ko "--frameworks rejects a full install" "exit 0"; else ok "--frameworks rejects a full install"; fi
if bash "$INSTALL" --frameworks --user-scope >/dev/null 2>&1; then ko "--frameworks rejects --user-scope" "exit 0"; else ok "--frameworks rejects --user-scope"; fi
rm -r "$HOME/.claude/rules"
rm -f "$REG"
bash "$INSTALL" "$WORK/with space" >/dev/null
export CLAUDE_CONFIG_DIR="$WORK/cfg dir"
bash "$INSTALL" --user-scope >/dev/null
check "--user-scope honours CLAUDE_CONFIG_DIR" "$(ls "$WORK/cfg dir/rules/good-practices")" "^python.md\$"
check "and leaves ~/.claude alone" "$(ls "$HOME/.claude/rules" 2>/dev/null || true)<end>" "^<end>\$"
check "an old registry is taken over" "$(cat "$WORK/cfg dir/good-practices-projects")" "with space"
out="$(bash "$INSTALL" --all-projects)"
check "--all-projects finds the global install there" "$out" "2 refreshed, 0 skipped, 0 failed"
unset CLAUDE_CONFIG_DIR

# --linters: a config only where the project has none.
p="$(project lint a.py b.go c.rb pyproject.toml .golangci.yaml)"
bash "$INSTALL" --linters --dry-run "$p" >/dev/null
check "--linters --dry-run writes nothing" "$(names "$p")" "^.golangci.yaml a.py b.go c.rb pyproject.toml \$"
out="$(bash "$INSTALL" --linters "$p")"
check "--linters adds the missing configs" "$(names "$p")" "^.golangci.yaml .rubocop.yml a.py b.go c.rb pyproject.toml ruff.toml \$"
check "--linters leaves an existing config" "$out" "= .golangci.yaml is yours"
echo "mine" >"$p/ruff.toml"
bash "$INSTALL" --linters "$p" >/dev/null
check "--linters never overwrites" "$(cat "$p/ruff.toml")" "^mine\$"
rm "$p/ruff.toml"; echo '[tool.ruff.lint]' >"$p/pyproject.toml"
check "--linters sees ruff in pyproject.toml" "$(bash "$INSTALL" --linters "$p")" "= pyproject.toml is yours"
check "--linters says when it has nothing" "$(bash "$INSTALL" --linters "$(project lint-none a.scala)")" "Nothing here has a starter config"

p="$(project lint-ts src/a.tsx)"
check "--linters covers TypeScript" "$(bash "$INSTALL" --linters "$p")" "\\+ eslint.config.mjs"
p="$(project lint-jvm A.java b.kt c.php)"
bash "$INSTALL" --linters "$p" >/dev/null
check "--linters covers PHP, Java and Kotlin" "$(names "$p")" "^A.java b.kt c.php detekt.yml phpstan.neon pmd.xml \$"
p="$(project lint-deno a.ts deno.json)"
check "--linters leaves deno lint to Deno" "$(bash "$INSTALL" --linters "$p")" "= deno.json is yours"

# The rule files themselves.
bad=""
for f in "$PKG"/rules/*.md; do
  name="$(basename "$f" .md)"
  n="$(awk '/^## More rules to follow/{exit} {print}' "$f" | wc -c | tr -d ' ')"
  [[ "$n" -le 9000 ]] || bad="$bad $name:$n-bytes-always-in-context"
  grep -q "Installed by good-practices-rules" "$f" || bad="$bad $name:no-mark"
  dup="$(grep '^- ' "$f" | sort | uniq -d | head -1)"
  [[ -z "$dup" ]] || bad="$bad $name:duplicate($dup)"
  case "$name" in
    00-how-to|secrets|repo|workflow) [[ "$(head -1 "$f")" != "---" ]] || bad="$bad $name:must-always-load" ;;
    *) [[ "$(sed -n '1p;2p' "$f")" == $'---\npaths:' && "$(sed -n '3,30p' "$f" | grep -c '^---$')" -ge 1 ]] || bad="$bad $name:no-paths" ;;
  esac
done
check "every rule file is well formed" "$bad<end>" "^<end>\$"

# With frontmatter that does not parse, Claude Code loads the rule everywhere, as if it had no paths.
bad=""
for f in "$PKG"/rules/*.md; do
  [[ "$(head -1 "$f")" == "---" ]] || continue
  odd="$(awk 'NR > 1 && /^---$/{exit} NR > 1' "$f" | grep -vE '^paths:$|^  - "[^"\\]+"$|^priority: [0-9]+$' || true)"
  [[ -z "$odd" ]] || bad="$bad $(basename "$f"):$odd"
done
check "every frontmatter is plain YAML: quoted paths, and maybe a priority" "$bad<end>" "^<end>\$"

# hook-n-hooks hands over the lowest priority first, in little room: a rule that applies only to some of the
# files it matches ("Only for Deno: ...") must not take the place of the one for the language.
bad=""
while IFS= read -r f; do
  grep -q '^priority: ' "$f" || bad="$bad $(basename "$f")"
done < <(grep -lE '^Only for ' "$PKG"/rules/*.md)
check "a rule for one framework says so with its priority" "$bad<end>" "^<end>\$"

# Every extension the installer knows is in the paths of a rule it installs for it: if not, the rule sits
# there and never loads.
bad=""
while IFS= read -r arm; do
  paths=""
  names="$(sed -n 's/.*echo "\([^"]*\)".*/\1/p' <<<"$arm")"
  for name in $names; do
    paths="$paths$(awk 'NR > 1 && /^---$/{exit} NR > 1' "$PKG/rules/$name.md")"$'\n'
  done
  while IFS= read -r ext; do
    [[ "$ext" != @* ]] || continue
    grep -qE "\\*\\.(\\{([^}]*,)?$ext(,[^}]*)?\\}|$ext)\"" <<<"$paths" || bad="$bad $ext"
  done < <(sed 's/).*//; s/ //g' <<<"$arm" | tr '|' '\n')
done < <(sed -n '/^rules_for() {/,/^}/p' "$INSTALL" | grep '[a-z]) echo "')
check "a rule loads for every extension the installer knows" "$bad<end>" "^<end>\$"

# Every name the installer can ask for exists, and every rule can be asked for.
asked="$(sed -n '/^rules_for() {/,/^}/p' "$INSTALL" | sed -n 's/.*echo "\([a-z -]*\)".*/\1/p' | tr ' ' '\n' | sed '/^$/d' | sort -u)"
missing=""
for f in $asked; do [[ -f "$PKG/rules/$f.md" ]] || missing="$missing $f"; done
check "every rule the installer asks for exists" "$missing<end>" "^<end>\$"
orphan=""
for f in "$PKG"/rules/*.md; do
  f="$(basename "$f" .md)"
  case "$f" in 00-how-to|secrets|repo|workflow) continue ;; esac
  grep -qx "$f" <<<"$asked" || orphan="$orphan $f"
done
check "every rule file belongs to some technology" "$orphan<end>" "^<end>\$"

# Relay (Rixmerz/relay-ade) names these files in crates/relay-core. Renaming one breaks it there: change both.
missing=""
for f in 00-how-to repo secrets workflow general rust html css typescript typescript-tests react deno python \
  python-tests go java java-tests kotlin csharp csharp-tests php ruby swift; do
  [[ -f "$PKG/rules/$f.md" ]] || missing="$missing $f"
done
check "the rule names Relay uses exist" "$missing<end>" "^<end>\$"

# Languages where building a query or a command from input is possible say how to avoid it in the part that loads.
missing=""
for f in python typescript go java kotlin csharp php ruby rust scala swift powershell plsql sql; do
  # Not a pipe: grep -q leaves at the first match, and awk then fails on the closed pipe now and then.
  grep -qiE 'SQL|bind' <<<"$(awk '/^## More rules to follow/{exit} {print}' "$PKG/rules/$f.md")" || missing="$missing $f"
done
check "SQL injection is in the part that loads" "$missing<end>" "^<end>\$"

echo "passed: $PASSED, failed: $FAILED"
[[ $FAILED -eq 0 ]]
