#!/usr/bin/env bash
# Install good-practice rules for Claude Code into <path>/.claude for every technology found under <path>.
#
# Usage: install.sh [--dry-run] [--all] [path]         (path defaults to the current directory)
#        install.sh --user-scope [--dry-run]           install the rules into ~/.claude, for all projects
#        install.sh --frameworks [--dry-run] [path]    add to a global install the framework rules <path> needs
#        install.sh --install-cmd                   put the `good-practices` command on the PATH
#        install.sh --check-update [path]           compare this package, the latest release and <path>'s rules
#        install.sh --update [install options]      pull the newest version, then install as usual
#        install.sh --update --all-projects         pull the newest version, then refresh every install
#        install.sh --linters [--dry-run] [path]    add starter linter configs where <path> has none
#        install.sh --org <name> <path>             start the organization standards block in <path>/CLAUDE.md
#
#   macOS/Linux: bash. Windows: Git Bash (ships with Git for Windows, which Claude Code also uses).
#
#   Walks <path> recursively (skipping node_modules, .git, dist, venv...; of bin, build, target and the
#   like it reads only the files git tracks) and collects the file extensions. If <path> holds several
#   repos, it installs the rules for all of them.
#   Writes <path>/.claude/rules/good-practices/*.md with each file's top rules and a pointer to its
#   full list, copied to <path>/.claude/good-practices-full/ so the pointer works even if this package
#   moves (docs/compact-benchmark.md: 17% less cost, no quality loss seen). Each rule
#   loads by itself when Claude touches a file in its language. Never deletes anything: adds what is
#   missing, updates its own files, backs up foreign ones and any you edited first, and moves its own files that a
#   newer version no longer ships into the backup.
#
#   --dry-run      show what it would do without writing
#   --all          install every rule regardless of the extensions found
#   --user-scope   install the rules into ~/.claude/rules/good-practices; each rule still loads only
#                  when Claude touches its language (don't combine with a per-project install). Leaves out
#                  the rules for one framework (Deno, Fresh, Hono): Claude Code chooses by file name
#                  alone, so there they would load in every TypeScript project.
#   --frameworks   install into <path> only the rules for the frameworks its manifests name, to go with
#                  a global install, which has the rest
#   --install-cmd  create `good-practices` (plus `good-practices.cmd` on Windows) in ~/.local/bin
#                  (~/bin on Windows), or in $GOOD_PRACTICES_BIN. Run it again if you move this folder.
#   --check-update show this package's version, the latest release on GitHub, and the version of the
#                  rules installed in <path> (or ~/.claude with --user-scope). Writes nothing.
#   --update       fast-forward this clone to its newest commit (git pull, so it can include changes that
#                  are not in a release yet), then run the install with the other options:
#                  `good-practices --update .` updates the package and this project.
#   --all-projects reinstall every project (and ~/.claude) this package installed into, with the
#                  options each was installed with. Each install records itself in
#                  ~/.claude/good-practices-projects; folders that are gone or have no rules are skipped.
#   --linters      write a starter config into <path> for each of Python (ruff), Go (golangci-lint), Ruby (RuboCop),
#                  TypeScript/JavaScript (ESLint), PHP (PHPStan), Java (PMD) and Kotlin (detekt) found there, with the checks that match these rules. A rule asks; a linter makes sure.
#                  Leaves an existing config as is. Installs no linter and no rule.
#   --org <name>   write an empty organization standards block into <path>/CLAUDE.md, where <path> is
#                  the folder that holds the organization's repositories (not a repository itself, so
#                  the block is never committed). Claude adds each organization-wide requirement there
#                  when a check fails for a reason no repository states. Leaves an existing block as is.
#   --version      print this package's version
#
#   ~/.claude means $CLAUDE_CONFIG_DIR when that is set, as in Claude Code itself.
set -euo pipefail

PKG="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PKG
readonly MARK="Installed by good-practices-rules"
# Below a .claude folder: a project's, or the user's own.
readonly DEST_SUB="rules/good-practices"
readonly FULL_SUB="good-practices-full"
readonly ORG_OPEN="<!-- good-practices:org-standards"
readonly ORG_CLOSE="<!-- /good-practices:org-standards -->"
readonly VERSION_FILE=".version"
readonly SUMS_FILE=".sums"
readonly REPO_URL="https://github.com/Rixmerz/good-practices-rules.git"
readonly PRUNE_DIRS=".git node_modules bower_components .venv venv __pycache__ .pytest_cache .mypy_cache
.tox site-packages dist .gradle .angular .next .nuxt .svelte-kit coverage vendor
.idea .vscode .terraform .claude"
# Build output in most projects, but source in some: only the files git tracks in them count.
readonly MAYBE_OUTPUT_DIRS="env build out target bin obj"

DRY=0
ALL=0
USER_SCOPE=0
FRAMEWORKS=0
TARGET="."
TARGET_SET=0
NEW=0
UPD=0
SAME=0
OBSOLETE=0
BACKED_UP=0
BACKUP_DIR=""
FULL_RULES=""
CHECK=0
UPDATE=0
ALL_PROJECTS=0
LINTERS=0
ORG=""
PASS=()

die() {
  local msg="$1"
  echo "error: $msg" >&2
  exit 1
}

usage() {
  awk 'NR > 1 && /^set -/ { exit } NR > 1' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

is_windows() {
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) return 0 ;;
    *) return 1 ;;
  esac
}

# The user's Claude Code folder: $CLAUDE_CONFIG_DIR, or ~/.claude.
user_claude_dir() {
  local dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
  if is_windows; then dir="$(cygpath -u "$dir")"; fi
  dir="${dir%/}"
  [[ "$dir" == /* ]] || dir="$PWD/$dir"
  echo "$dir"
}
USER_CLAUDE="$(user_claude_dir)"
readonly USER_CLAUDE
readonly REGISTRY="$USER_CLAUDE/good-practices-projects"
# The .claude folder this run installs into; main() sets it.
BASE=""

# Shorten a path below the home folder to ~/...
tilde() {
  local home="~" # not expanded: it is printed
  case "$1" in
    "$HOME"/*) echo "$home/${1#"$HOME"/}" ;;
    *) echo "$1" ;;
  esac
}

# Where a compact rule says its full list is. A project's rules may be committed, so they name no folder of
# this machine.
full_pointer() {
  if [[ $USER_SCOPE -eq 1 ]]; then
    tilde "$BASE/$FULL_SUB/$1.md"
  else
    echo ".claude/$FULL_SUB/$1.md (in the .claude folder that holds this file)"
  fi
}

# Put `good-practices` on the PATH: a wrapper that calls this install.sh (not a symlink, which Git Bash
# on Windows copies instead of linking). On Windows it also writes a .cmd for cmd and PowerShell.
install_cmd() {
  local bin_dir
  local self="$PKG/install.sh"
  if is_windows; then
    bin_dir="${GOOD_PRACTICES_BIN:-$HOME/bin}"
  else
    bin_dir="${GOOD_PRACTICES_BIN:-$HOME/.local/bin}"
  fi
  mkdir -p "$bin_dir"
  printf '#!/usr/bin/env bash\n# Generated by good-practices-rules (install.sh --install-cmd).\nexec bash %q "$@"\n' \
    "$self" > "$bin_dir/good-practices"
  chmod +x "$bin_dir/good-practices"
  echo "==> created $bin_dir/good-practices -> $self"
  if is_windows; then
    printf '@echo off\r\n"%s" "%s" %%*\r\n' "$(cygpath -w "$(command -v bash)")" "$self" > "$bin_dir/good-practices.cmd"
    echo "==> created $bin_dir/good-practices.cmd (cmd and PowerShell)"
    echo "    To use it outside Git Bash, add $(cygpath -w "$bin_dir") to your user Path (PowerShell):"
    echo "    [Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path','User') + ';$(cygpath -w "$bin_dir")', 'User')"
  fi
  if [[ ":$PATH:" != *":$bin_dir:"* ]]; then
    echo "==> warning: $bin_dir is not on the PATH. Add this to your ~/.zshrc or ~/.bashrc:"
    echo "    export PATH=\"$bin_dir:\$PATH\""
  fi
  echo "    Usage: good-practices [--dry-run] [--all] [path] | good-practices --user-scope"
  return 0
}

pkg_version() {
  tr -d '[:space:]' <"$PKG/VERSION" 2>/dev/null || echo "unknown"
}

# True when version $2 is newer than $1.
is_newer() {
  [[ "$1" != "$2" && "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n 1)" == "$2" ]]
}

# The checksum of a file's content, without its name.
sum_of() {
  cksum <"$1"
}

# True when an installed rule no longer has the content the installer wrote. Installs older than the
# checksum file cannot tell, so any of their files may have been edited.
edited() {
  local recorded
  recorded="$(sed -n "s|^$(basename "$1") ||p" "$(dirname "$1")/$SUMS_FILE" 2>/dev/null || true)"
  [[ "$recorded" != "$(sum_of "$1")" ]]
}

# True for a rule about one framework, which its `paths:` cannot tell from the rest of the language.
for_one_framework() {
  grep -qs '^Only for ' "$PKG/rules/$1.md"
}

# True when dir has rules of this package.
has_rules() {
  grep -qs "$MARK" "$1"/*.md
}

# Record the checksum of the rules just written to dir, for edited(). A rule this run did not write
# keeps its old line, so an edit to it still shows.
write_sums() {
  local dir="$1"
  shift
  local rule
  local tmp="$dir/$SUMS_FILE.tmp.$$"
  {
    for rule in "$@"; do printf '%s.md %s\n' "$rule" "$(sum_of "$dir/$rule.md")"; done
    awk -v now=" $* " '{r = $1; sub(/\.md$/, "", r)} index(now, " " r " ") == 0' "$dir/$SUMS_FILE" 2>/dev/null || true
  } >"$tmp"
  mv "$tmp" "$dir/$SUMS_FILE"
}

# True when this clone lacks commits that are on the remote's default branch, which --update would pull.
behind_remote() {
  [[ -d "$PKG/.git" ]] || return 1
  local head
  head="$(git ls-remote "$REPO_URL" HEAD 2>/dev/null | cut -f1)"
  [[ -n "$head" ]] || return 1
  ! git -C "$PKG" merge-base --is-ancestor "$head" HEAD 2>/dev/null
}

# Compare the rules installed in dest with what this package would install, whatever their version says.
check_content() {
  local dest="$1"
  local how="$2"
  local file name src full stale="" mine=""
  local tmp
  tmp="$(mktemp)"
  for file in "$dest"/*.md; do
    grep -qs "$MARK" "$file" || continue
    name="$(basename "$file")"
    src="$PKG/rules/$name"
    full="$BASE/$FULL_SUB/$name"
    if [[ -f "$src" ]]; then
      compact_rule "$src" "$(full_pointer "${name%.md}")" >"$tmp"
      if cmp -s "$tmp" "$file"; then
        if grep -q '^## More rules to follow' "$src" && ! cmp -s "$src" "$full"; then stale="$stale $name"; fi
        continue
      fi
    fi
    if [[ -f "$dest/$SUMS_FILE" ]] && edited "$file"; then mine="$mine $name"; else stale="$stale $name"; fi
  done
  rm -f "$tmp"
  [[ -z "$stale" ]] || echo "==> content : differs from the package:$stale. Refresh with: good-practices $how"
  [[ -z "$mine" ]] || echo "==> edited  : by hand since the install:$mine. A refresh replaces them and keeps a backup"
  [[ -n "$stale$mine" ]] || echo "==> content : same as the package"
}

# The highest vX.Y.Z tag on GitHub, without the v; empty when it cannot be reached.
latest_release() {
  git ls-remote --tags --refs "$REPO_URL" 'v*' 2>/dev/null |
    sed -n 's|.*refs/tags/v\([0-9][0-9.]*\)$|\1|p' | sort -V | tail -n 1
}

check_update() {
  local ver latest dest installed how
  ver="$(pkg_version)"
  how="$TARGET"
  [[ $USER_SCOPE -eq 0 ]] || how="--user-scope"
  echo "==> package : $ver ($PKG)"
  latest="$(latest_release)"
  if [[ -z "$latest" ]]; then
    echo "==> latest  : unknown (could not reach $REPO_URL)"
  elif is_newer "$ver" "$latest"; then
    echo "==> latest  : $latest, newer. Update with: good-practices --update $how"
  elif behind_remote; then
    echo "==> latest  : $latest, but the repository has newer unreleased changes. Get them with: good-practices --update $how"
  else
    echo "==> latest  : $latest, up to date"
  fi
  if [[ "$TARGET" == "$PKG" ]]; then
    echo "==> project : this is the package folder; pass a project path, or --user-scope for $(tilde "$USER_CLAUDE")"
    return 0
  fi
  dest="$BASE/$DEST_SUB"
  if [[ -f "$dest/$VERSION_FILE" ]]; then
    installed="$(tr -d '[:space:]' <"$dest/$VERSION_FILE")"
    if is_newer "$installed" "$ver"; then
      echo "==> project : $installed, older than the package. Refresh with: good-practices $how"
    else
      echo "==> project : $installed, same version as the package ($dest)"
    fi
    check_content "$dest" "$how"
  elif grep -qs "$MARK" "$dest/00-how-to.md"; then
    echo "==> project : installed before 0.10.0, which kept no version. Refresh with: good-practices $how"
  else
    echo "==> project : no rules installed in $dest"
  fi
  return 0
}

# Older versions kept the registry in ~/.claude even when CLAUDE_CONFIG_DIR was set. Take its projects over.
adopt_registry() {
  local old="$HOME/.claude/good-practices-projects"
  [[ "$old" != "$REGISTRY" && -f "$old" && ! -f "$REGISTRY" && $DRY -eq 0 ]] || return 0
  mkdir -p "$(dirname "$REGISTRY")"
  awk -F'\t' '$2 != "--user-scope"' "$old" >"$REGISTRY"
}

# One install at a time rewrites the registry: of two at once, the last would drop the other's line.
# A file that bash itself creates only if absent (noclobber): macOS has no flock, and the mkdir of
# Ubuntu 26.04 can succeed for two at once. A lock an interrupted install left is taken over after a minute.
lock_registry() {
  local lock="$REGISTRY.lock"
  local tries=0
  until (set -C; : >"$lock") 2>/dev/null; do
    if [[ -n "$(find "$lock" -maxdepth 0 -mmin +1 2>/dev/null)" ]]; then
      rm -f "$lock"
      continue
    fi
    tries=$((tries + 1))
    [[ $tries -lt 100 ]] || die "another install holds $lock; remove it if none is running"
    sleep 0.1
  done
}

# Record a finished install in the registry, one "path<TAB>options" line per target, for --all-projects.
register_target() {
  local opts=""
  if [[ $USER_SCOPE -eq 1 ]]; then
    opts="--user-scope"
  elif [[ $ALL -eq 1 ]]; then
    opts="--all"
  elif [[ $FRAMEWORKS -eq 1 ]]; then
    opts="--frameworks"
  fi
  mkdir -p "$(dirname "$REGISTRY")"
  lock_registry
  adopt_registry
  local tmp="$REGISTRY.tmp.$$"
  {
    # Compare the whole path: another project's may end with this one.
    [[ ! -f "$REGISTRY" ]] || GP_TARGET="$TARGET" awk -F'\t' '$1 != ENVIRON["GP_TARGET"]' "$REGISTRY"
    printf '%s\t%s\n' "$TARGET" "$opts"
  } >"$tmp"
  mv "$tmp" "$REGISTRY"
  rm -f "$REGISTRY.lock"
}

# Reinstall every registered target with the options it was installed with.
refresh_all() {
  adopt_registry
  [[ -s "$REGISTRY" ]] || { echo "==> no installs recorded in $REGISTRY yet; install a project first"; return 0; }
  local path opts base done_n=0 skipped=0 failed=0
  local args
  while IFS=$'\t' read -r path opts; do
    [[ -n "$path" ]] || continue
    base="$path/.claude"
    [[ "$opts" != "--user-scope" ]] || base="$USER_CLAUDE"
    if ! has_rules "$base/$DEST_SUB"; then
      echo "==> skip   : $path (no rules installed there any more)"
      skipped=$((skipped + 1))
      continue
    fi
    args=()
    [[ $DRY -eq 0 ]] || args+=(--dry-run)
    if [[ "$opts" == "--user-scope" ]]; then
      args+=(--user-scope)
    else
      [[ -z "$opts" ]] || args+=("$opts")
      args+=("$path")
    fi
    echo "==> project: $path"
    if bash "$PKG/install.sh" "${args[@]}" </dev/null | sed 's/^/    /'; then
      done_n=$((done_n + 1))
    else
      failed=$((failed + 1))
    fi
  done <"$REGISTRY"
  echo "==> all projects: $done_n refreshed, $skipped skipped, $failed failed"
  [[ $failed -eq 0 ]]
}

# Fast-forward this clone, then run the new install.sh with the remaining options.
update_pkg() {
  [[ -d "$PKG/.git" ]] || die "$PKG is not a git clone; download the latest release from ${REPO_URL%.git}/releases"
  [[ -z "$(git -C "$PKG" status --porcelain)" ]] || die "$PKG has local changes; commit or stash them first"
  local before
  before="$(pkg_version)"
  if [[ $DRY -eq 1 ]]; then
    echo "==> package : $before; --dry-run: not pulling, only showing the install"
    exec bash "$PKG/install.sh" ${PASS[@]+"${PASS[@]}"}
  fi
  git -C "$PKG" pull --ff-only --quiet || die "git pull failed in $PKG"
  echo "==> package : $before -> $(pkg_version)"
  exec bash "$PKG/install.sh" ${PASS[@]+"${PASS[@]}"}
}

# Print, one per line, the lowercase extensions and special markers found under root.
scan_tokens() {
  local root="$1"
  local prune=()
  local d
  local maybe=()
  for d in $PRUNE_DIRS; do
    prune+=(-name "$d" -o)
  done
  for d in $MAYBE_OUTPUT_DIRS; do
    maybe+=(-name "$d" -o)
  done
  unset 'maybe[${#maybe[@]}-1]'
  # The folder itself may have one of these names; only those inside it are skipped.
  prune+=(\( "${maybe[@]}" \) ! -path "$root")
  {
    find "$root" \( -type d \( "${prune[@]}" \) -prune \) -o -type f -print 2>/dev/null || true
    tracked_output "$root" "${maybe[@]}"
  } | scan_paths
  scan_frameworks "$root" "${prune[@]}"
  scan_contents "$root" "${prune[@]}"
  return 0
}

# Print the files git tracks inside folders that usually hold build output (a bin/ with scripts).
tracked_output() {
  local root="$1"
  shift
  local dir file name
  find "$root" \( -type d \( -name node_modules -o -name .git -o -name .venv -o -name venv -o -name vendor \) -prune \) \
    -o \( -type d \( "$@" \) ! -path "$root" -print -prune \) 2>/dev/null |
    while IFS= read -r dir; do
      git -C "$dir" ls-files -z . 2>/dev/null | tr '\0' '\n' | while IFS= read -r file; do
        echo "$dir/$file"
        # A script without an extension is known by its first line.
        name="${file##*/}"
        [[ "$name" == *.* || ! -f "$dir/$file" ]] || shebang_token <"$dir/$file"
      done || true
    done || true
}

# Print a file name whose extension stands for the interpreter in the first line of stdin, if it is a script.
shebang_token() {
  local first=""
  IFS= read -r -n 200 first 2>/dev/null || true
  [[ "$first" == '#!'* ]] || return 0
  case "$first" in
    *python*) echo "script.py" ;;
    *ruby*) echo "script.rb" ;;
    *node*) echo "script.js" ;;
    *php*) echo "script.php" ;;
    *bash*|*zsh*|*ksh*|*/sh|*/sh\ *|*env\ sh*) echo "script.sh" ;;
  esac
  return 0
}

# What only the content of a file tells: scripts without an extension, and Oracle SQL.
scan_contents() {
  local root="$1"
  shift
  local file
  find "$root" \( -type d \( "$@" \) -prune \) -o -type f ! -name '*.*' -size -200 -print 2>/dev/null |
    while IFS= read -r file; do
      shebang_token <"$file" 2>/dev/null || true
    done | sed 's/^script\.//' | sort -u
  # Read to the end instead of grep -q, which would stop find halfway and fail the pipe.
  if [[ -n "$(find "$root" \( -type d \( "$@" \) -prune \) -o -type f -name '*.sql' \
    -exec grep -liE 'varchar2|execute immediate|dbms_[a-z]+\.|create or replace (editionable )?package' {} + 2>/dev/null)" ]]; then
    echo "@oracle"
  fi
  return 0
}

# Turn paths into lowercase extensions and special markers.
scan_paths() {
    awk -F/ '{
      name = $NF
      if (name ~ /^(Dockerfile|Containerfile)/ || tolower(name) ~ /\.dockerfile$/) print "@docker"
      if (name == "angular.json") print "@angular"
      if (name ~ /\.component\.ts$/) print "@angular"
      if ($0 ~ /\/\.github\/workflows\/[^\/]+\.ya?ml$/ || name ~ /^action\.ya?ml$/) print "@gha"
      if (name ~ /^kustomization\.ya?ml$/ || name == "Chart.yaml") print "@k8s"
      if ($0 ~ /\/(k8s|kubernetes|manifests|charts|helm|overlays)\/.*\.ya?ml$/) print "@k8s"
      n = split(name, parts, ".")
      if (n > 1 && parts[1] != "") print tolower(parts[n])
      if (name == "Rakefile" || name == "Gemfile") print "rb"
    }' | sort -u
  return 0
}

# Frameworks are found by name in the dependency manifests, not by file extension.
scan_frameworks() {
  local root="$1"
  shift
  local manifest
  while IFS= read -r manifest; do
    case "$manifest" in
      */deno.json|*/deno.jsonc) echo "@deno" ;;
    esac
    if grep -Eq '"(jsr:|npm:)?@?hono(@[^"]*)?"|jsr:@hono/hono|npm:hono' "$manifest"; then
      echo "@hono"
    fi
    # shellcheck disable=SC2016 # a literal "$fresh/": the import-map prefix of Fresh 1.x
    if grep -Eq '\$fresh/|@fresh/core' "$manifest"; then
      echo "@fresh"
    fi
  done < <(find "$root" \( -type d \( "$@" \) -prune \) -o -type f \
    \( -name deno.json -o -name deno.jsonc -o -name package.json -o -name import_map.json \) -print 2>/dev/null)
  return 0
}

# Map an extension or marker to its rule files.
rules_for() {
  local token="$1"
  case "$token" in
    ts|js|mjs|cjs|mts|cts) echo "typescript typescript-style typescript-tests general" ;;
    @angular) echo "angular typescript typescript-style typescript-tests html css general" ;;
    java) echo "java java-style java-tests general" ;;
    py|pyi) echo "python python-tests general" ;;
    go) echo "go general" ;;
    php) echo "php general" ;;
    kt|kts) echo "kotlin general" ;;
    cs|csproj|vb|vbproj) echo "csharp csharp-tests general" ;;
    rb|rake|gemspec) echo "ruby general" ;;
    rs) echo "rust general" ;;
    swift) echo "swift general" ;;
    scala|sc|sbt) echo "scala general" ;;
    tf|tfvars|hcl) echo "terraform" ;;
    jsx|tsx) echo "react typescript typescript-style typescript-tests general" ;;
    html|htm) echo "html" ;;
    css|scss|sass|less) echo "css" ;;
    xml|xsd|xsl|xslt|wsdl|pom) echo "xml" ;;
    sh|bash|zsh|ksh) echo "shell" ;;
    vue|svelte|astro) echo "html css typescript typescript-style general" ;;
    razor|cshtml) echo "html csharp general" ;;
    sql) echo "sql" ;;
    @oracle|pks|pkb|pls|plb|pck|trg) echo "sql plsql" ;;
    ps1|psm1|psd1) echo "powershell" ;;
    @docker) echo "docker" ;;
    @k8s) echo "kubernetes" ;;
    @gha) echo "github-actions" ;;
    @deno) echo "deno" ;;
    @fresh) echo "fresh deno react" ;;
    @hono) echo "hono" ;;
    *) echo "" ;;
  esac
  return 0
}

# Copy src to dst: create it, or update it. A file from elsewhere, or one of ours edited since the
# install, is backed up first.
put() {
  local src="$1"
  local dst="$2"
  local rel="${dst#"$TARGET"/}"
  if [[ -f "$dst" ]]; then
    if cmp -s "$src" "$dst"; then
      SAME=$((SAME + 1))
      return 0
    fi
    local why=""
    if ! grep -q "$MARK" "$dst"; then
      why="not from this package"
    elif edited "$dst"; then
      why="edited since the install"
      [[ -f "$(dirname "$dst")/$SUMS_FILE" ]] || why="may have your edits"
      BACKED_UP=$((BACKED_UP + 1))
    fi
    if [[ -z "$why" ]]; then
      echo "  ~ $rel"
    else
      echo "  ~ $rel ($why; backed up to ${BACKUP_DIR#"$TARGET"/})"
      if [[ $DRY -eq 0 ]]; then
        mkdir -p "$BACKUP_DIR"
        cp -p "$dst" "$BACKUP_DIR/"
      fi
    fi
    UPD=$((UPD + 1))
  else
    echo "  + $rel"
    NEW=$((NEW + 1))
  fi
  if [[ $DRY -eq 0 ]]; then
    mkdir -p "$(dirname "$dst")"
    cp "$src" "$dst"
  fi
  return 0
}

# Move into the backup folder every file of ours that this version no longer ships, so a renamed or
# removed rule never sits next to its replacement. A global install also drops the rules for one framework.
retire_obsolete() {
  local dir="$1"
  local backup="$2"
  local file why
  for file in "$dir"/*.md; do
    [[ -f "$file" ]] || continue
    why="no longer in the package"
    if [[ -f "$PKG/rules/$(basename "$file")" ]]; then
      [[ $USER_SCOPE -eq 1 ]] || continue
      for_one_framework "$(basename "$file" .md)" || continue
      why="for one framework"
    fi
    grep -q "$MARK" "$file" || continue
    echo "  - ${file#"$TARGET"/} ($why; moved to ${backup#"$TARGET"/})"
    OBSOLETE=$((OBSOLETE + 1))
    if [[ $DRY -eq 0 ]]; then
      mkdir -p "$backup"
      mv "$file" "$backup/"
    fi
  done
  return 0
}

# Print a rule file without its "More rules to follow" section, ending with a pointer to its full copy.
compact_rule() {
  local src="$1"
  local pointer="$2"
  local more
  more="$(awk '/^## More rules to follow/{on=1; next} on && /^- /{n++} END{print n+0}' "$src")"
  # Everything before the section, without the blank lines it leaves at the end.
  awk '/^## More rules to follow/{exit} {print}' "$src" | awk 'NF{for(;n>0;n--)print ""; print; next}{n++}'
  if [[ "$more" -gt 0 ]]; then
    printf '\n%s more rules, by their analyzer title: %s\n' "$more" "$pointer"
  fi
}

# Copy a rule's full list next to the installed rules, outside .claude/rules so it never loads by itself.
# One edited since the install is backed up first, like a rule.
put_full() {
  local src="$1"
  local dst="$2"
  grep -q '^## More rules to follow' "$src" || return 0
  FULL_RULES="$FULL_RULES $(basename "$dst" .md)"
  cmp -s "$src" "$dst" && return 0
  if [[ -f "$dst" ]] && edited "$dst"; then
    local why="edited since the install"
    [[ -f "$(dirname "$dst")/$SUMS_FILE" ]] || why="may have your edits"
    echo "  ~ ${dst#"$TARGET"/} ($why; backed up to ${BACKUP_DIR#"$TARGET"/}/$FULL_SUB)"
    BACKED_UP=$((BACKED_UP + 1))
    if [[ $DRY -eq 0 ]]; then
      mkdir -p "$BACKUP_DIR/$FULL_SUB"
      cp -p "$dst" "$BACKUP_DIR/$FULL_SUB/"
    fi
  fi
  [[ $DRY -eq 0 ]] || return 0
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
}

# Start the organization standards block in $TARGET/CLAUDE.md. $TARGET must hold the organization's
# repositories without being one, so the block is never committed.
install_org() {
  local file="$TARGET/CLAUDE.md"
  [[ "$ORG" =~ ^[A-Za-z0-9._-]+$ ]] || die "--org takes a name made of letters, digits, '.', '_' or '-'"
  if git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    die "$TARGET is inside a git repository; pass the folder that holds the repositories, so the block is never committed"
  fi
  if grep -qsF "$ORG_OPEN" "$file"; then
    echo "==> org    : $file already has an organization standards block; left as is"
    return 0
  fi
  echo "==> org    : organization standards for $ORG in $file"
  if [[ $DRY -eq 1 ]]; then
    echo "==> DRY RUN: nothing is written"
    return 0
  fi
  local sep=""
  [[ ! -s "$file" ]] || sep=$'\n'
  {
    printf '%s' "$sep"
    printf '%s name="%s" -->\n' "$ORG_OPEN" "$ORG"
    printf '# Organization standards: %s\n\n' "$ORG"
    printf '%s\n' "Requirements for every repository under this folder that no repository states: a CI step, a deploy" \
      "policy, a platform limit. This file sits outside the repositories and is never committed; never copy" \
      "these requirements into a repository file or a commit." \
      "" \
      "Add a requirement only after a check failed for that reason, as one line under Requirements:" \
      "a list item saying what a change must do, ending with \`(source: <the check that enforces it>)\`." \
      "If one contradicts a repository's own CLAUDE.md or AGENTS.md, say so and ask the user." \
      "" \
      "## Requirements" \
      "" \
      "$ORG_CLOSE"
  } >>"$file"
  echo "    Open Claude Code in any repository under $TARGET: this CLAUDE.md loads with it."
}

# Offer the checks that match the rules as linter configs: a rule only asks. $1: language and file name in
# linters/; $2: name in the project; the rest: files that mean the project has its own.
put_linter() {
  local src="$PKG/linters/$1"
  local dst="$TARGET/$2"
  shift # what is left starts with the name in the project: that file counts as the project's own too
  local own
  for own in "$@"; do
    [[ -f "$TARGET/$own" ]] || continue
    # pyproject.toml holds the settings of many tools.
    [[ "$own" != pyproject.toml ]] || grep -q '^\[tool\.ruff' "$TARGET/$own" || continue
    echo "  = $own is yours; left as is. Compare it with $src"
    return 0
  done
  echo "  + ${dst#"$TARGET"/}"
  [[ $DRY -eq 1 ]] || cp "$src" "$dst"
}

install_linters() {
  local tokens
  tokens=" $(scan_tokens "$TARGET" | sort -u | tr '\n' ' ')"
  echo "==> linters: $TARGET"
  [[ $DRY -eq 0 ]] || echo "==> DRY RUN: nothing is written"
  local any=0
  if [[ "$tokens" == *" py "* ]]; then
    any=1
    put_linter ruff.toml ruff.toml .ruff.toml pyproject.toml
  fi
  if [[ "$tokens" == *" go "* ]]; then
    any=1
    put_linter golangci.yml .golangci.yml .golangci.yaml .golangci.toml .golangci.json
  fi
  if [[ "$tokens" == *" rb "* ]]; then
    any=1
    put_linter rubocop.yml .rubocop.yml
  fi
  if [[ "$tokens" =~ \ ([mc]?[jt]s|[jt]sx)\  ]]; then
    any=1
    put_linter eslint.config.mjs eslint.config.mjs eslint.config.js eslint.config.cjs eslint.config.ts \
      eslint.config.mts eslint.config.cts .eslintrc .eslintrc.js .eslintrc.cjs .eslintrc.json .eslintrc.yml \
      .eslintrc.yaml biome.json biome.jsonc deno.json deno.jsonc
    echo "    ESLint needs: npm install --save-dev eslint typescript typescript-eslint"
  fi
  if [[ "$tokens" == *" php "* ]]; then
    any=1
    put_linter phpstan.neon phpstan.neon phpstan.neon.dist phpstan.dist.neon psalm.xml psalm.xml.dist
    echo "    PHPStan needs: composer require --dev phpstan/phpstan phpstan/phpstan-strict-rules spaze/phpstan-disallowed-calls"
  fi
  if [[ "$tokens" == *" java "* ]]; then
    any=1
    put_linter pmd.xml pmd.xml ruleset.xml pmd-ruleset.xml config/pmd/ruleset.xml checkstyle.xml config/checkstyle/checkstyle.xml
  fi
  if [[ "$tokens" == *" kt "* ]]; then # not kts: a Java project may build with it
    any=1
    put_linter detekt.yml detekt.yml .detekt.yml detekt.yaml config/detekt/detekt.yml config/detekt.yml
  fi
  if [[ $any -eq 1 ]]; then
    echo "    Run the linter in CI: these files are yours, and no later install changes them."
  else
    echo "    Nothing here has a starter config: they exist for Python, Go, Ruby, TypeScript, JavaScript, PHP, Java and Kotlin."
  fi
}

main() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dry-run) DRY=1; PASS+=("$1") ;;
      --all) ALL=1; PASS+=("$1") ;;
      --compact) ;; # the only mode since 0.8.0; accepted so older commands still work
      --user-scope) USER_SCOPE=1; PASS+=("$1") ;;
      --frameworks) FRAMEWORKS=1; PASS+=("$1") ;;
      --install-cmd) install_cmd; exit 0 ;;
      --check-update) CHECK=1 ;;
      --update) UPDATE=1 ;;
      --all-projects) ALL_PROJECTS=1; PASS+=("$1") ;;
      --linters) LINTERS=1 ;;
      --org) [[ $# -ge 2 && "$2" != -* ]] || die "--org needs a name"; ORG="$2"; shift ;;
      --version) pkg_version; exit 0 ;;
      -h|--help) usage ;;
      -*) die "unknown option: $1 (see --help)" ;;
      *) TARGET="$1"; TARGET_SET=1; PASS+=("$1") ;;
    esac
    shift
  done
  [[ $UPDATE -eq 0 ]] || update_pkg
  if [[ $ALL_PROJECTS -eq 1 ]]; then
    [[ $TARGET_SET -eq 0 && $USER_SCOPE -eq 0 && $ALL -eq 0 ]] || die "--all-projects takes no path, --all or --user-scope: it reuses each install's own"
    refresh_all
    exit $?
  fi
  if [[ $USER_SCOPE -eq 1 ]]; then
    [[ $TARGET_SET -eq 0 ]] || die "--user-scope installs into $(tilde "$USER_CLAUDE"); it takes no path"
    TARGET="$HOME"
    ALL=1
  fi
  [[ $FRAMEWORKS -eq 0 || $ALL -eq 0 ]] || die "--frameworks takes only a path (and --dry-run)"
  [[ -d "$TARGET" ]] || die "directory not found: $TARGET"
  [[ -d "$PKG/rules" ]] || die "missing $PKG/rules"
  TARGET="$(cd "$TARGET" && pwd)"
  BASE="$TARGET/.claude"
  [[ $USER_SCOPE -eq 0 ]] || BASE="$USER_CLAUDE"
  if [[ -n "$ORG" ]]; then
    [[ $USER_SCOPE -eq 0 && $ALL -eq 0 && $CHECK -eq 0 ]] || die "--org takes only a path (and --dry-run)"
    install_org
    exit 0
  fi
  if [[ $LINTERS -eq 1 ]]; then
    [[ $USER_SCOPE -eq 0 && $ALL -eq 0 && $CHECK -eq 0 ]] || die "--linters takes only a path (and --dry-run)"
    [[ "$TARGET" != "$PKG" ]] || die "the target is this package itself"
    install_linters
    exit 0
  fi
  if [[ $CHECK -eq 1 ]]; then
    check_update
    exit 0
  fi
  [[ "$TARGET" != "$PKG" ]] || die "the target is this package itself"
  BACKUP_DIR="$BASE/good-practices-backup/$(date +%Y%m%d-%H%M%S)"

  local wanted="00-how-to secrets repo workflow"
  local found=""
  local token
  local mapped
  if [[ $ALL -eq 1 ]]; then
    local f
    for f in "$PKG"/rules/*.md; do
      f="$(basename "$f" .md)"
      [[ $USER_SCOPE -eq 0 ]] || ! for_one_framework "$f" || continue
      wanted="$wanted $f"
    done
  else
    while IFS= read -r token; do
      mapped="$(rules_for "$token")"
      if [[ -n "$mapped" ]]; then
        found="$found ${token#@}"
        wanted="$wanted $mapped"
      fi
    done < <(scan_tokens "$TARGET" | sort -u)
  fi
  wanted="$(echo "$wanted" | tr ' ' '\n' | sed '/^$/d' | sort -u | tr '\n' ' ')"
  if [[ $FRAMEWORKS -eq 1 ]]; then
    ! grep -qs "$MARK" "$BASE/$DEST_SUB/00-how-to.md" || die "$TARGET has its own install, framework rules included; refresh it without --frameworks"
    local all_wanted="$wanted"
    wanted=""
    for token in $all_wanted; do
      ! for_one_framework "$token" || wanted="$wanted $token"
    done
    if [[ -z "$wanted" ]] && ! has_rules "$BASE/$DEST_SUB"; then
      echo "==> $TARGET names no framework that has its own rules; nothing to add"
      return 0
    fi
  fi

  echo "==> target : $BASE"
  if [[ $USER_SCOPE -eq 1 ]]; then
    echo "==> scope  : global, every project (each rule loads when Claude touches its language)"
  elif [[ $ALL -eq 1 ]]; then
    echo "==> found  : everything (--all)"
  else
    echo "==> found  :${found:- nothing recognizable; common rules only}"
  fi
  [[ $DRY -eq 0 ]] || echo "==> DRY RUN: nothing is written"

  COMPACT_DIR="$(mktemp -d)"
  trap 'rm -rf "$COMPACT_DIR"' EXIT
  local rule
  for rule in $wanted; do
    [[ -f "$PKG/rules/$rule.md" ]] || die "missing $PKG/rules/$rule.md"
    compact_rule "$PKG/rules/$rule.md" "$(full_pointer "$rule")" >"$COMPACT_DIR/$rule.md"
    put_full "$PKG/rules/$rule.md" "$BASE/$FULL_SUB/$rule.md"
    put "$COMPACT_DIR/$rule.md" "$BASE/$DEST_SUB/$rule.md"
  done
  retire_obsolete "$BASE/$DEST_SUB" "$BACKUP_DIR"
  retire_obsolete "$BASE/$FULL_SUB" "$BACKUP_DIR/$FULL_SUB"
  if [[ $DRY -eq 0 ]]; then
    pkg_version >"$BASE/$DEST_SUB/$VERSION_FILE"
    # shellcheck disable=SC2086 # one argument per rule name; they hold no spaces
    write_sums "$BASE/$DEST_SUB" $wanted
    # shellcheck disable=SC2086 # as above
    [[ -z "$FULL_RULES" ]] || write_sums "$BASE/$FULL_SUB" $FULL_RULES
    register_target
  fi

  local other
  other="$(grep -L "$MARK" "$BASE/$DEST_SUB"/*.md 2>/dev/null || true)"
  if [[ -n "$other" ]]; then
    echo "==> warning: these files in ${BASE#"$TARGET"/}/$DEST_SUB/ are not from this package and may repeat rules:"
    local line
    while IFS= read -r line; do
      echo "    ${line#"$TARGET"/}"
    done <<<"$other"
  fi
  if [[ $USER_SCOPE -eq 0 && $FRAMEWORKS -eq 0 ]] && grep -qs "$MARK" "$USER_CLAUDE/$DEST_SUB/00-how-to.md"; then
    echo "==> warning: the rules are also installed globally ($(tilde "$USER_CLAUDE/$DEST_SUB")); with both, Claude loads each rule twice."
    echo "    Keep one. Drop the global install: rm -r \"$USER_CLAUDE/$DEST_SUB\""
    echo "    or this project's:                rm -r \"$BASE/$DEST_SUB\""
    echo "    and then add only its framework rules, if it has any: good-practices --frameworks \"$TARGET\""
  fi
  if [[ $USER_SCOPE -eq 1 ]]; then
    local dir dups=""
    while IFS= read -r dir; do
      [[ -n "$dir" && "$dir" != "$HOME" ]] || continue
      ! grep -qs "$MARK" "$dir/.claude/$DEST_SUB/00-how-to.md" || dups="$dups    $dir/.claude/$DEST_SUB"$'\n'
    done < <({ pwd; cut -f1 "$REGISTRY" 2>/dev/null || true; } | sort -u)
    if [[ -n "$dups" ]]; then
      echo "==> warning: these projects also have the rules installed; with both, Claude loads each rule twice:"
      printf '%s' "$dups"
      echo "    Keep one: drop the project copy (rm -r <path>) or this global install."
    fi
  fi
  echo "==> new: $NEW, updated: $UPD, unchanged: $SAME, retired: $OBSOLETE (version $(pkg_version))"
  if [[ $BACKED_UP -gt 0 ]]; then
    echo "==> replaced $BACKED_UP file(s) that had, or may have had, your edits. Keep your own rules in"
    echo "    .claude/rules/<name>.md, outside good-practices/: Claude loads them too and no install touches them."
  fi
  if [[ $USER_SCOPE -eq 1 ]]; then
    echo "    They apply to every project from the next Claude Code session."
    echo "    In a project that uses Deno, Fresh or Hono, add its rules with: good-practices --frameworks <path>"
  else
    echo "    Open Claude Code in $TARGET so it picks up the rules for every repo inside it."
  fi
  return 0
}

main "$@"
