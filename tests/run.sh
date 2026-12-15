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
check "installed files are compact" "$(cat "$p/.claude/rules/good-practices/python.md")" "more rules, by their analyzer title: $PKG/rules/python.md"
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

echo "passed: $PASSED, failed: $FAILED"
[[ $FAILED -eq 0 ]]
