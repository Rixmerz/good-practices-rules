#!/usr/bin/env bash
# Tests for install.sh. Run: bash tests/run.sh   (needs bash and git; no network)
set -euo pipefail

PKG="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL="$PKG/install.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
# A fake HOME: installs record themselves in ~/.claude, which must not be the real one.
export HOME="$WORK/home"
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
check "installed files are compact" "$(cat "$p/.claude/rules/good-practices/python.md")" "more rules, by their analyzer title: $p/.claude/good-practices-full/python.md"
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

echo "passed: $PASSED, failed: $FAILED"
[[ $FAILED -eq 0 ]]
