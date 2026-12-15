#!/usr/bin/env bats
# Unit tests for nx CLI commands (pin, rollback, scope remove, scope edit, help)
bats_require_minimum_version 1.5.0

# bats-support is not vendored; this stands in for its `fail`.
fail() {
  printf '%s\n' "$*" >&2
  return 1
}

NX_SCRIPT="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)/.assets/lib/nx.sh"

setup() {
  TEST_DIR="$(mktemp -d)"
  export HOME="$TEST_DIR"

  mkdir -p "$TEST_DIR/bin"
  printf '#!/bin/sh\nexit 0\n' >"$TEST_DIR/bin/nix"
  chmod +x "$TEST_DIR/bin/nix"
  export PATH="$TEST_DIR/bin:$PATH"

  ENV_DIR="$HOME/.config/nix-env"
  mkdir -p "$ENV_DIR/scopes"

  # shellcheck source=../../.assets/lib/nx.sh
  source "$NX_SCRIPT"
  nx() { nx_main "$@"; }
}

teardown() {
  rm -rf "$TEST_DIR"
}

# -- help ---------------------------------------------------------------------

@test "nx help shows usage" {
  run nx help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: nx"* ]]
  [[ "$output" == *"install"* ]]
  [[ "$output" == *"upgrade"* ]]
  [[ "$output" == *"pin"* ]]
  [[ "$output" == *"rollback"* ]]
}

@test "nx without args shows help" {
  run nx
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: nx"* ]]
}

@test "nx unknown command shows error" {
  run nx fakecmd
  [ "$status" -eq 1 ]
  [[ "$output" == *"Unknown command"* ]]
}

# -- per-command --help -------------------------------------------------------

@test "--help prints help for every verb and subverb without running it" {
  # Every command word sequence from the manifest, so a new verb is covered
  # the day it is added. setup is excluded: nix/setup.sh owns its --help.
  local surface paths path flag
  surface="$(dirname "$NX_SCRIPT")/nx_surface.json"
  paths="$(
    python3 - "$surface" <<'PY'
import json, sys
for v in json.load(open(sys.argv[1]))["verbs"]:
    if v["name"] in ("help", "setup"):
        continue
    for name in [v["name"]] + v.get("aliases", []):
        print(name)
    for sv in v.get("subverbs", []):
        for name in [sv["name"]] + sv.get("aliases", []):
            print(v["name"], name)
PY
  )"
  [ -n "$paths" ]
  printf '#!/bin/sh\necho "nix $*" >>"%s"\n' "$TEST_DIR/nix.log" >"$TEST_DIR/bin/nix"
  : >"$TEST_DIR/nix.log"
  while IFS= read -r path; do
    for flag in --help -h; do
      # shellcheck disable=SC2086 # path is the space-separated command words
      run nx $path $flag
      [ "$status" -eq 0 ] || fail "nx $path $flag exited $status: $output"
      [[ "$output" == "Usage: nx "* ]] || fail "nx $path $flag printed no usage: $output"
    done
  done <<<"$paths"
  [[ ! -s "$TEST_DIR/nix.log" ]] || fail "a --help run reached nix: $(cat "$TEST_DIR/nix.log")"
}

@test "--help after arguments still prints help" {
  run nx scope add myscope --help
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage: nx scope add <scope> [packages...]"* ]]
  [[ ! -f "$ENV_DIR/scopes/local_myscope.nix" ]]
}

@test "nx setup --help does not clone a missing repo" {
  run nx setup --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"none is on disk"* ]]
  [ ! -e "$HOME/source/repos/szymonos/envy-nx" ]
}

@test "nx setup --help is forwarded to nix/setup.sh" {
  local _repo="$TEST_DIR/repo"
  mkdir -p "$_repo/nix" "$HOME/.config/dev-env"
  printf '#!/bin/sh\necho "setup.sh called with: $*"\n' >"$_repo/nix/setup.sh"
  printf '{"repo_path": "%s"}\n' "$_repo" >"$HOME/.config/dev-env/install.json"
  run nx setup --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"setup.sh called with: --help"* ]]
}

# -- scope help (no default to list) ------------------------------------------

@test "nx scope without subcommand shows help" {
  run nx scope
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: nx scope"* ]]
  [[ "$output" == *"list"* ]]
  [[ "$output" == *"add"* ]]
  [[ "$output" == *"edit"* ]]
  [[ "$output" == *"remove"* ]]
}

# -- pin set (no args = read from flake.lock) ---------------------------------

@test "pin set without rev reads from flake.lock" {
  cat >"$ENV_DIR/flake.lock" <<'EOF'
{
  "nodes": {
    "nixpkgs": {
      "locked": {
        "rev": "abc123def456"
      }
    }
  }
}
EOF
  run nx pin set
  [ "$status" -eq 0 ]
  [[ "$output" == *"Pinned nixpkgs to abc123def456"* ]]
  [ -f "$ENV_DIR/pinned_rev" ]
  [ "$(tr -d '[:space:]' <"$ENV_DIR/pinned_rev")" = "abc123def456" ]
}

@test "pin set with explicit rev uses that rev" {
  run nx pin set deadbeef123
  [ "$status" -eq 0 ]
  [[ "$output" == *"Pinned nixpkgs to deadbeef123"* ]]
  [ "$(tr -d '[:space:]' <"$ENV_DIR/pinned_rev")" = "deadbeef123" ]
}

@test "pin set without rev fails when no flake.lock" {
  run nx pin set
  [ "$status" -eq 1 ]
  [[ "$output" == *"No flake.lock found"* ]]
}

@test "pin set overwrites existing pin" {
  printf 'oldrev\n' >"$ENV_DIR/pinned_rev"
  run nx pin set newrev
  [ "$status" -eq 0 ]
  [ "$(tr -d '[:space:]' <"$ENV_DIR/pinned_rev")" = "newrev" ]
}

# -- pin show -----------------------------------------------------------------

@test "pin show displays current pin" {
  printf 'abc123\n' >"$ENV_DIR/pinned_rev"
  run nx pin show
  [ "$status" -eq 0 ]
  [[ "$output" == *"Pinned to:"* ]]
  [[ "$output" == *"abc123"* ]]
}

@test "pin show reports no pin when file missing" {
  run nx pin show
  [ "$status" -eq 0 ]
  [[ "$output" == *"No pin set"* ]]
}

# -- pin remove ---------------------------------------------------------------

@test "pin remove deletes pin file" {
  printf 'abc123\n' >"$ENV_DIR/pinned_rev"
  run nx pin remove
  [ "$status" -eq 0 ]
  [[ "$output" == *"Pin removed"* ]]
  [ ! -f "$ENV_DIR/pinned_rev" ]
}

@test "pin remove reports no pin when file missing" {
  run nx pin remove
  [ "$status" -eq 0 ]
  [[ "$output" == *"No pin set"* ]]
}

# -- pin help -----------------------------------------------------------------

@test "pin help shows usage" {
  run nx pin help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: nx pin"* ]]
  [[ "$output" == *"set"* ]]
  [[ "$output" == *"remove"* ]]
  [[ "$output" == *"show"* ]]
}

@test "pin without subcommand shows current pin status" {
  run nx pin
  [ "$status" -eq 0 ]
  [[ "$output" == *"No pin set"* ]]
}

# -- upgrade: revision ladder -------------------------------------------------

# `nix` is stubbed to exit 0 for everything in setup(); these helpers swap in a
# logging stub so a test can assert which nix subcommand actually ran.
_stub_nix_log() {
  cat >"$TEST_DIR/bin/nix" <<EOF
#!/bin/sh
echo "\$@" >>"$TEST_DIR/nix.log"
exit 0
EOF
  chmod +x "$TEST_DIR/bin/nix"
  : >"$TEST_DIR/nix.log"
}

# Fails only on `profile upgrade`, so the flake lock still gets rewritten -
# exactly the window the flake.lock backup exists to cover.
_stub_nix_fail_profile_upgrade() {
  cat >"$TEST_DIR/bin/nix" <<EOF
#!/bin/sh
echo "\$@" >>"$TEST_DIR/nix.log"
case "\$*" in
"profile upgrade"*) exit 1 ;;
esac
exit 0
EOF
  chmod +x "$TEST_DIR/bin/nix"
  : >"$TEST_DIR/nix.log"
}

_write_lock() {
  cat >"$ENV_DIR/flake.lock" <<EOF
{"nodes":{"nixpkgs":{"locked":{"lastModified":$1,"rev":"locked000"}}}}
EOF
}

_write_rev() {
  cat >"$ENV_DIR/nixpkgs_rev.json" <<EOF
{"rev":"$1","lastModified":$2}
EOF
}

@test "upgrade reads pinned_rev file when present" {
  printf 'pinnedabc123\n' >"$ENV_DIR/pinned_rev"
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"pinning nixpkgs to pinnedabc123"* ]]
}

@test "upgrade uses the validated rev when unpinned" {
  _stub_nix_log
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"using validated nixpkgs"* ]]
  grep -q 'flake lock --override-input nixpkgs github:nixos/nixpkgs/validatedrev' "$TEST_DIR/nix.log"
  ! grep -q 'flake update' "$TEST_DIR/nix.log"
}

@test "upgrade --latest opts out of the validated rev" {
  _stub_nix_log
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  run nx upgrade --latest
  [ "$status" -eq 0 ]
  [[ "$output" == *"not validated by CI"* ]]
  grep -q 'flake update' "$TEST_DIR/nix.log"
}

@test "upgrade refuses to downgrade below the locked revision" {
  _stub_nix_log
  # locked is newer than validated: the state left by `nx upgrade --latest`
  # while the CI bump lags behind.
  _write_lock 2000000000
  _write_rev validatedrev 1000000000
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"already at or ahead"* ]]
  [[ "$output" == *"nx pin set"* ]]
  [[ ! -s "$TEST_DIR/nix.log" ]]
}

@test "upgrade keeps the lock when no validated rev is synced" {
  _stub_nix_log
  _write_lock 1000000000
  rm -f "$ENV_DIR/nixpkgs_rev.json"
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"no validated revision found"* ]]
  ! grep -q 'flake' "$TEST_DIR/nix.log"
}

@test "upgrade rejects an unknown flag" {
  run nx upgrade --bogus
  [ "$status" -eq 1 ]
  [[ "$output" == *"unknown flag"* ]]
}

# -- upgrade: failed lock ------------------------------------------------------

# Fails `flake lock` the first $1 times it runs; everything else succeeds.
_stub_nix_fail_lock() {
  cat >"$TEST_DIR/bin/nix" <<EOF
#!/bin/sh
echo "\$@" >>"$TEST_DIR/nix.log"
case "\$*" in
"flake lock"*) [ "\$(grep -c '^flake lock' "$TEST_DIR/nix.log")" -gt $1 ] || exit 1 ;;
esac
exit 0
EOF
  chmod +x "$TEST_DIR/bin/nix"
  : >"$TEST_DIR/nix.log"
}

@test "upgrade retries a failed lock once and warns at the end that it stayed behind" {
  _stub_nix_fail_lock 2
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"flake lock failed - retrying once"* ]]
  [[ "$output" == *"nixpkgs not upgraded: could not lock validatedrev - still on locked000"* ]]
  [[ "$output" == *"run nx upgrade to retry"* ]]
  [ "$(grep -c '^flake lock' "$TEST_DIR/nix.log")" -eq 2 ]
}

@test "upgrade prints no warning when the retried lock succeeds" {
  _stub_nix_fail_lock 1
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"retrying once"* ]]
  [[ "$output" != *"not upgraded"* ]]
}

# -- upgrade: transactional failure -------------------------------------------

@test "upgrade restores the previous flake.lock when profile upgrade fails" {
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  local _before
  _before="$(cat "$ENV_DIR/flake.lock")"
  # The lock rewrite has to actually happen for the restore to mean anything.
  cat >"$TEST_DIR/bin/nix" <<EOF
#!/bin/sh
case "\$*" in
"flake lock"*) echo '{"nodes":{"nixpkgs":{"locked":{"lastModified":2000000000,"rev":"newrev"}}}}' >"$ENV_DIR/flake.lock" ; exit 0 ;;
"profile upgrade"*) exit 1 ;;
esac
exit 0
EOF
  chmod +x "$TEST_DIR/bin/nix"
  run nx upgrade
  [ "$status" -eq 1 ]
  [[ "$output" == *"restored the previous flake.lock"* ]]
  [[ "$(cat "$ENV_DIR/flake.lock")" == "$_before" ]]
}

@test "upgrade records the failed attempt for nx doctor" {
  _stub_nix_fail_profile_upgrade
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  run nx upgrade
  [ "$status" -eq 1 ]
  [[ -f "$ENV_DIR/last_upgrade_error" ]]
  grep -q 'validatedrev' "$ENV_DIR/last_upgrade_error"
}

@test "upgrade clears a previous failure marker on success" {
  _stub_nix_log
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  printf '2026-01-01T00:00:00Z\told\n' >"$ENV_DIR/last_upgrade_error"
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ ! -f "$ENV_DIR/last_upgrade_error" ]]
}

@test "upgrade leaves no stray flake.lock backup behind on success" {
  _stub_nix_log
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ -z "$(find "$ENV_DIR" -name 'flake.lock.bak.*' 2>/dev/null)" ]]
}

@test "upgrade restores the previous flake.lock when interrupted" {
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  local _before
  _before="$(cat "$ENV_DIR/flake.lock")"
  # $PPID of the stub is the subshell holding the INT trap - the process a
  # terminal Ctrl-C reaches alongside nix.
  cat >"$TEST_DIR/bin/nix" <<EOF
#!/bin/sh
case "\$*" in
"flake lock"*) echo '{"nodes":{"nixpkgs":{"locked":{"lastModified":2000000000,"rev":"newrev"}}}}' >"$ENV_DIR/flake.lock" ; exit 0 ;;
"profile upgrade"*) echo called >"$TEST_DIR/upgrade.log" ; kill -INT \$PPID ; exit 1 ;;
esac
exit 0
EOF
  chmod +x "$TEST_DIR/bin/nix"
  run nx upgrade
  [ "$status" -eq 130 ]
  [[ "$output" == *"interrupted - restored the previous flake.lock"* ]]
  [[ "$(cat "$ENV_DIR/flake.lock")" == "$_before" ]]
  [[ ! -f "$ENV_DIR/last_upgrade_error" ]]
}

@test "upgrade hands off to the source repo's setup.sh when it is on disk" {
  local _repo="$TEST_DIR/repo"
  mkdir -p "$_repo/nix" "$HOME/.config/dev-env"
  printf '#!/bin/sh\necho "setup.sh called with: $*"\n' >"$_repo/nix/setup.sh"
  printf '{"repo_path": "%s"}\n' "$_repo" >"$HOME/.config/dev-env/install.json"
  run nx upgrade --latest
  [ "$status" -eq 0 ]
  [[ "$output" == *"setup.sh called with: --skip-configure --latest"* ]]
}

@test "upgrade falls back to an in-place upgrade without the source repo" {
  _stub_nix_log
  _write_lock 1000000000
  _write_rev validatedrev 2000000000
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"source repo not found"* ]]
  grep -q 'profile upgrade nix-env' "$TEST_DIR/nix.log"
}

# -- scope remove with local_ prefix -----------------------------------------

@test "scope remove handles local_ prefix transparently" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
    "local_devtools"
  ];
}
EOF
  mkdir -p "$ENV_DIR/local/scopes"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/local/scopes/devtools.nix"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/scopes/local_devtools.nix"

  run nx scope remove devtools
  [ "$status" -eq 0 ]
  [[ "$output" == *"removed scope: devtools"* ]]
  # config.nix should no longer have local_devtools
  run ! grep -q 'local_devtools' "$ENV_DIR/config.nix"
  # scope files should be cleaned up
  [ ! -f "$ENV_DIR/local/scopes/devtools.nix" ]
  [ ! -f "$ENV_DIR/scopes/local_devtools.nix" ]
}

@test "scope remove handles repo scope by name" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
    "python"
  ];
}
EOF
  run nx scope remove python
  [ "$status" -eq 0 ]
  [[ "$output" == *"removed scope: python"* ]]
  run ! grep -q '"python"' "$ENV_DIR/config.nix"
  grep -q '"shell"' "$ENV_DIR/config.nix"
}

@test "scope remove cleans orphaned overlay files" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
  ];
}
EOF
  mkdir -p "$ENV_DIR/local/scopes"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/local/scopes/orphan.nix"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/scopes/local_orphan.nix"

  run nx scope remove orphan
  [ "$status" -eq 0 ]
  [ ! -f "$ENV_DIR/local/scopes/orphan.nix" ]
  [ ! -f "$ENV_DIR/scopes/local_orphan.nix" ]
}

@test "scope remove multiple scopes at once" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
    "python"
    "local_devtools"
  ];
}
EOF
  mkdir -p "$ENV_DIR/local/scopes"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/local/scopes/devtools.nix"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/scopes/local_devtools.nix"

  run nx scope remove python devtools
  [ "$status" -eq 0 ]
  [[ "$output" == *"removed scope: python"* ]]
  [[ "$output" == *"removed scope: devtools"* ]]
  grep -q '"shell"' "$ENV_DIR/config.nix"
  run ! grep -q '"python"' "$ENV_DIR/config.nix"
  run ! grep -q 'local_devtools' "$ENV_DIR/config.nix"
}

@test "scope remove reports unknown scope" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
  ];
}
EOF
  run nx scope remove nonexistent
  [[ "$output" == *"is not configured"* ]]
}

# -- scope edit ---------------------------------------------------------------

@test "scope edit fails for nonexistent scope" {
  run nx scope edit nonexistent
  [ "$status" -eq 1 ]
  [[ "$output" == *"not found"* ]]
}

@test "scope edit opens file and syncs copy" {
  mkdir -p "$ENV_DIR/local/scopes"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/local/scopes/mytools.nix"
  # use 'true' as EDITOR to simulate a no-op edit
  EDITOR=true run nx scope edit mytools
  [ "$status" -eq 0 ]
  [[ "$output" == *"Synced scope"* ]]
  [ -f "$ENV_DIR/scopes/local_mytools.nix" ]
}

@test "scope edit falls back to vi when EDITOR unset" {
  mkdir -p "$ENV_DIR/local/scopes"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/local/scopes/mytools.nix"
  # create a fake vi that exits immediately
  printf '#!/bin/sh\nexit 0\n' >"$TEST_DIR/bin/vi"
  chmod +x "$TEST_DIR/bin/vi"
  unset EDITOR
  run nx scope edit mytools
  [ "$status" -eq 0 ]
}

# -- scope add with packages (validation stubbed) ----------------------------

@test "scope add creates scope and reports guidance" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [];
}
EOF
  run nx scope add newscope
  [ "$status" -eq 0 ]
  [[ "$output" == *"Created scope"* ]]
  [[ "$output" == *"nx scope add newscope"* ]]
  [ -f "$ENV_DIR/local/scopes/newscope.nix" ]
}

@test "scope add to existing scope without packages shows hint" {
  mkdir -p "$ENV_DIR/local/scopes"
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/local/scopes/existing.nix"
  run nx scope add existing
  [ "$status" -eq 0 ]
  [[ "$output" == *"already exists"* ]]
}

# -- scope list ---------------------------------------------------------------

@test "scope list shows installed scopes" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
    "python"
  ];
}
EOF
  run nx scope list
  [ "$status" -eq 0 ]
  [[ "$output" == *"shell"* ]]
  [[ "$output" == *"python"* ]]
}

@test "scope list shows local scopes with indicator" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
    "local_devtools"
  ];
}
EOF
  run nx scope list
  [ "$status" -eq 0 ]
  [[ "$output" == *"devtools"* ]]
  [[ "$output" == *"(local)"* ]]
  # should not show the local_ prefix
  run ! grep -q 'local_devtools' <<<"$output"
}

@test "scope list discovers orphaned local scopes from filesystem" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
  ];
}
EOF
  # local_test.nix exists on disk but "local_test" is NOT in config.nix
  printf '{ pkgs }: with pkgs; []\n' >"$ENV_DIR/scopes/local_test.nix"
  run nx scope list
  [ "$status" -eq 0 ]
  [[ "$output" == *"shell"* ]]
  [[ "$output" == *"test"* ]]
  [[ "$output" == *"(local)"* ]]
}

@test "scope list shows no scopes when empty" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [];
}
EOF
  run nx scope list
  [ "$status" -eq 0 ]
  [[ "$output" == *"No scopes"* ]]
}

# -- scope show ---------------------------------------------------------------

@test "scope show displays packages in a scope" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
  ];
}
EOF
  cat >"$ENV_DIR/scopes/shell.nix" <<'EOF'
{ pkgs }: with pkgs; [
  fzf
  bat
  ripgrep
]
EOF
  run nx scope show shell
  [ "$status" -eq 0 ]
  [[ "$output" == *"fzf"* ]]
  [[ "$output" == *"bat"* ]]
  [[ "$output" == *"ripgrep"* ]]
}

@test "scope show reports unknown scope" {
  run nx scope show nonexistent
  [[ "$output" == *"not found"* ]] || [[ "$output" == *"No scope file"* ]]
}

# -- scope tree ---------------------------------------------------------------

@test "scope tree shows scopes with packages" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
  ];
}
EOF
  cat >"$ENV_DIR/scopes/shell.nix" <<'EOF'
{ pkgs }: with pkgs; [
  fzf
  bat
]
EOF
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [
  git
]
EOF
  run nx scope tree
  [ "$status" -eq 0 ]
  [[ "$output" == *"shell"* ]]
  [[ "$output" == *"fzf"* ]]
}

# -- _nx_scope_file_add helper ------------------------------------------------

@test "scope_file_add adds packages to scope file" {
  local file="$TEST_DIR/test.nix"
  printf '{ pkgs }: with pkgs; []\n' >"$file"
  _nx_scope_file_add "$file" httpie jq
  # verify the file contains the packages
  grep -q 'httpie' "$file"
  grep -q 'jq' "$file"
}

@test "scope_file_add deduplicates existing packages" {
  local file="$TEST_DIR/test.nix"
  cat >"$file" <<'EOF'
{ pkgs }: with pkgs; [
  httpie
]
EOF
  run _nx_scope_file_add "$file" httpie
  [[ "$output" == *"already in scope"* ]]
}

@test "scope_file_add sorts packages" {
  local file="$TEST_DIR/test.nix"
  printf '{ pkgs }: with pkgs; []\n' >"$file"
  _nx_scope_file_add "$file" zoxide bat httpie
  # read in order
  local pkgs
  pkgs="$(_nx_scope_pkgs "$file")"
  local first second third
  first="$(echo "$pkgs" | sed -n '1p')"
  second="$(echo "$pkgs" | sed -n '2p')"
  third="$(echo "$pkgs" | sed -n '3p')"
  [ "$first" = "bat" ]
  [ "$second" = "httpie" ]
  [ "$third" = "zoxide" ]
}

# -- _nx_validate_pkg helper --------------------------------------------------

@test "validate_pkg returns success for valid package" {
  # override nix to echo a name
  printf '#!/bin/sh\necho "test-1.0"\n' >"$TEST_DIR/bin/nix"
  chmod +x "$TEST_DIR/bin/nix"
  run _nx_validate_pkg testpkg
  [ "$status" -eq 0 ]
}

@test "validate_pkg returns failure for invalid package" {
  printf '#!/bin/sh\nexit 1\n' >"$TEST_DIR/bin/nix"
  chmod +x "$TEST_DIR/bin/nix"
  run _nx_validate_pkg fakepkg
  [ "$status" -ne 0 ]
}

# -- rollback -----------------------------------------------------------------

@test "rollback succeeds when nix profile rollback succeeds" {
  run nx rollback
  [ "$status" -eq 0 ]
  [[ "$output" == *"Rolled back"* ]]
  [[ "$output" == *"Restart your shell"* ]]
}

@test "rollback fails when nix profile rollback fails" {
  printf '#!/bin/sh\nexit 1\n' >"$TEST_DIR/bin/nix"
  chmod +x "$TEST_DIR/bin/nix"
  run nx rollback
  [ "$status" -eq 1 ]
  [[ "$output" == *"rollback failed"* ]]
}

# -- profile ------------------------------------------------------------------

@test "profile help shows usage with regenerate" {
  run nx profile help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: nx profile"* ]]
  [[ "$output" == *"regenerate"* ]]
  [[ "$output" == *"doctor"* ]]
}

@test "profile regenerate creates managed blocks" {
  # nx.sh's _nx_profile_regenerate sources profile_block.sh via _nx_find_lib,
  # which resolves to the real .assets/lib/profile_block.sh next to the
  # already-sourced nx.sh. Mirror the pattern from test_profile_block.bats /
  # test_profile_migration.bats so this test exercises the production
  # manage_block contract instead of an inline stub of it.
  touch "$HOME/.bashrc"
  run nx profile regenerate
  [ "$status" -eq 0 ]
  [[ "$output" == *"Regenerated"* ]]
  grep -qF '# >>> env:managed >>>' "$HOME/.bashrc"
  grep -qF '# >>> nix:managed >>>' "$HOME/.bashrc"
}

@test "profile regenerate --dry-run --shell bash prints both blocks with begin/end tags" {
  run nx profile regenerate --dry-run --shell bash
  [ "$status" -eq 0 ]
  [[ "$output" == *"# >>> env:managed >>>"* ]]
  [[ "$output" == *"# <<< env:managed <<<"* ]]
  [[ "$output" == *"# >>> nix:managed >>>"* ]]
  [[ "$output" == *"# <<< nix:managed <<<"* ]]
}

@test "profile regenerate --dry-run does not modify any rc file" {
  printf '# pre-existing bashrc\n' >"$HOME/.bashrc"
  printf '# pre-existing zshrc\n' >"$HOME/.zshrc"
  local _bash_before _zsh_before _bash_after _zsh_after
  _bash_before="$(md5sum "$HOME/.bashrc" | cut -d' ' -f1)"
  _zsh_before="$(md5sum "$HOME/.zshrc" | cut -d' ' -f1)"
  run nx profile regenerate --dry-run --shell bash
  [ "$status" -eq 0 ]
  run nx profile regenerate --dry-run --shell zsh
  [ "$status" -eq 0 ]
  _bash_after="$(md5sum "$HOME/.bashrc" | cut -d' ' -f1)"
  _zsh_after="$(md5sum "$HOME/.zshrc" | cut -d' ' -f1)"
  [ "$_bash_before" = "$_bash_after" ]
  [ "$_zsh_before" = "$_zsh_after" ]
}

@test "profile regenerate --dry-run --shell zsh emits zsh-only sections" {
  # Stage a zsh-autosuggestions plugin file so the renderer's zsh-plugin
  # discovery branch fires and the output is materially different from bash.
  mkdir -p "$HOME/.zsh/zsh-autosuggestions"
  touch "$HOME/.zsh/zsh-autosuggestions/zsh-autosuggestions.zsh"
  run nx profile regenerate --dry-run --shell zsh
  [ "$status" -eq 0 ]
  [[ "$output" == *"bindkey '^ ' autosuggest-accept"* ]]
  [[ "$output" == *"zsh-autosuggestions/zsh-autosuggestions.zsh"* ]]
  run nx profile regenerate --dry-run --shell bash
  [ "$status" -eq 0 ]
  [[ "$output" != *"bindkey '^ ' autosuggest-accept"* ]]
  [[ "$output" != *"zsh-autosuggestions/zsh-autosuggestions.zsh"* ]]
}

@test "profile regenerate clears _comp_setup before sourcing zsh-autocomplete" {
  # The plugin skips its own compinit when the marker is set, which leaves its
  # Completions/ dir unscanned. Anything earlier in .zshrc that ran compinit
  # (sdkman-init.sh, Docker Desktop) sets it.
  mkdir -p "$HOME/.zsh/zsh-autocomplete" "$HOME/.zsh/zsh-autosuggestions"
  touch "$HOME/.zsh/zsh-autocomplete/zsh-autocomplete.plugin.zsh"
  touch "$HOME/.zsh/zsh-autosuggestions/zsh-autosuggestions.zsh"
  run nx profile regenerate --dry-run --shell zsh
  [ "$status" -eq 0 ]
  [[ "$output" == *"unset _comp_setup _comp_dumpfile"$'\n'"source \"\$HOME/.zsh/zsh-autocomplete/"* ]] ||
    fail "marker not cleared immediately before the plugin: $output"
  # only zsh-autocomplete needs it - one occurrence, not one per plugin
  [ "$(printf '%s\n' "$output" | grep -c 'unset _comp_setup')" -eq 1 ]
}

@test "profile regenerate guards compdef after the plugins, before the consumers" {
  # `fzf --zsh`, `uv generate-shell-completion zsh` and `kubectl completion zsh`
  # all end in a compdef call. Without the guard a plain zsh reports
  # "(eval):N: command not found: compdef" for each one on every shell start.
  mkdir -p "$HOME/.zsh/zsh-autocomplete" "$HOME/.nix-profile/bin" "$HOME/.config/shell"
  touch "$HOME/.zsh/zsh-autocomplete/zsh-autocomplete.plugin.zsh"
  touch "$HOME/.config/shell/completions.zsh"
  printf '#!/bin/sh\nexit 0\n' >"$HOME/.nix-profile/bin/uv"
  chmod +x "$HOME/.nix-profile/bin/uv"
  run nx profile regenerate --dry-run --shell zsh
  [ "$status" -eq 0 ]
  # the guard has to land after the plugins (so it cannot pre-empt one that
  # owns compinit) and before every consumer
  [[ "$output" == *"# :zsh plugins"*"# :compinit"*"# :completions"*"# :uv"* ]]
  [[ "$output" == *'(( ${+functions[compdef]} )) || { autoload -Uz compinit && compinit -i }'* ]]
  # bash has no compdef - the guard is zsh-only
  run nx profile regenerate --dry-run --shell bash
  [[ "$output" != *"# :compinit"* ]]
}

@test "profile regenerate bash block sources cleanly in a bash without completion" {
  # git runs `!` credential helpers through a minimal bash that has no
  # `complete` builtin, and that bash sources ~/.bashrc when SSH_CLIENT is set.
  # Every stub emits a `complete` call, so any unguarded completion or prompt
  # section fails the non-interactive source.
  mkdir -p "$HOME/.nix-profile/bin" "$HOME/.config/shell" "$HOME/.config/nix-env/omp" "$HOME/google-cloud-sdk/bin"
  for b in fzf uv uvx kubectl oh-my-posh starship; do
    printf '#!/bin/sh\necho "complete -F _f %s"\n' "$b" >"$HOME/.nix-profile/bin/$b"
    chmod +x "$HOME/.nix-profile/bin/$b"
  done
  cp "${NX_SCRIPT%/lib/nx.sh}/config/shell_cfg/completions.bash" "$HOME/.config/shell/"
  echo 'complete -F _f gcloud' >"$HOME/google-cloud-sdk/completion.bash.inc"
  touch "$HOME/.config/nix-env/omp/theme.omp.json"
  nx profile regenerate --dry-run --shell bash >"$TEST_DIR/rc"

  run bash --norc -c 'enable -n complete; . "$1"' _ "$TEST_DIR/rc"
  [ -z "$output" ] || fail "non-interactive source printed: $output"
  # `bash -i` would grab the controlling terminal and get stopped when the
  # suite runs as a background job, so force the guard open instead.
  for f in "$TEST_DIR/rc" "$HOME/.config/shell/completions.bash"; do
    sed 's/\[\[ \$- == \*i\* \]\]/true/' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
  done
  run bash --norc -c '. "$1" 2>/dev/null; complete -p nx k make uv fzf gcloud starship' _ "$TEST_DIR/rc"
  [ "$status" -eq 0 ] || fail "guarded sections lost completions: $output"
}

@test "profile regenerate --dry-run --shell bash succeeds when rc file does not exist" {
  rm -f "$HOME/.bashrc" "$HOME/.zshrc"
  run nx profile regenerate --dry-run --shell bash
  [ "$status" -eq 0 ]
  [[ "$output" == *"# >>> nix:managed >>>"* ]]
}

@test "profile regenerate --dry-run without --shell exits non-zero with usage hint" {
  run nx profile regenerate --dry-run
  [ "$status" -ne 0 ]
  [[ "$output" == *"--shell bash|zsh"* ]]
}

# -- overlay help -------------------------------------------------------------

@test "overlay help shows usage" {
  run nx overlay help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: nx overlay"* ]]
  [[ "$output" == *"browse <repo>"* ]]
}

# -- install/remove: _nx_apply integration ------------------------------------

@test "install calls _nx_apply after adding a package" {
  _nx_validate_pkg() { return 0; }
  _nx_apply() { printf 'APPLY_CALLED\n'; }
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [ git ]
EOF
  cat >"$ENV_DIR/config.nix" <<'EOF'
{ isInit = false; scopes = []; }
EOF
  run nx install ripgrep
  [[ "$output" == *"APPLY_CALLED"* ]]
}

@test "remove calls _nx_apply after removing a package" {
  _nx_apply() { printf 'APPLY_CALLED\n'; }
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [ git ]
EOF
  cat >"$ENV_DIR/config.nix" <<'EOF'
{ isInit = false; scopes = []; }
EOF
  printf 'ripgrep\nfd\n' | _nx_write_pkgs
  run nx remove ripgrep
  [[ "$output" == *"APPLY_CALLED"* ]]
}

# -- install/remove: transactional rollback on apply failure ------------------
# Guards the partial-install divergence: packages.nix is written BEFORE the slow
# `nix profile upgrade`, so a failed/cancelled apply must roll the manifest back
# so the declared state matches the profile (else every later upgrade re-fails on
# a name-valid but unbuildable package).

@test "install rolls back packages.nix (removed) when apply fails and file was absent" {
  _nx_validate_pkg() { return 0; }
  _nx_apply() { return 1; } # simulate build/download failure
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [ git ]
EOF
  cat >"$ENV_DIR/config.nix" <<'EOF'
{ isInit = false; scopes = []; }
EOF
  [ ! -f "$ENV_DIR/packages.nix" ]
  run nx install ripgrep
  [ "$status" -eq 1 ]
  [[ "$output" == *"rolled back"* ]]
  # manifest is back to its pre-install state (absent) - not left ahead of the profile
  [ ! -f "$ENV_DIR/packages.nix" ]
}

@test "install rolls back packages.nix to prior content when apply fails" {
  _nx_validate_pkg() { return 0; }
  _nx_apply() { return 1; }
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [ git ]
EOF
  cat >"$ENV_DIR/config.nix" <<'EOF'
{ isInit = false; scopes = []; }
EOF
  printf 'fd\n' | _nx_write_pkgs
  run nx install ripgrep
  [ "$status" -eq 1 ]
  # ripgrep must NOT persist; fd (the pre-existing extra) must remain
  run _nx_read_pkgs
  [[ "$output" == *"fd"* ]]
  [[ "$output" != *"ripgrep"* ]]
}

@test "install keeps change and leaves no .bak files when apply succeeds" {
  _nx_validate_pkg() { return 0; }
  _nx_apply() { printf 'APPLY_CALLED\n'; }
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [ git ]
EOF
  cat >"$ENV_DIR/config.nix" <<'EOF'
{ isInit = false; scopes = []; }
EOF
  run nx install ripgrep
  [[ "$output" == *"APPLY_CALLED"* ]]
  run _nx_read_pkgs
  [[ "$output" == *"ripgrep"* ]]
  # no leftover backup temp files in the env dir
  run find "$ENV_DIR" -maxdepth 1 -name 'packages.nix.bak.*'
  [ -z "$output" ]
}

@test "remove rolls back packages.nix when apply fails" {
  _nx_apply() { return 1; }
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [ git ]
EOF
  cat >"$ENV_DIR/config.nix" <<'EOF'
{ isInit = false; scopes = []; }
EOF
  printf 'ripgrep\nfd\n' | _nx_write_pkgs
  run nx remove ripgrep
  [ "$status" -eq 1 ]
  # both packages must survive the failed removal
  run _nx_read_pkgs
  [[ "$output" == *"ripgrep"* ]]
  [[ "$output" == *"fd"* ]]
}

# -- search -------------------------------------------------------------------

@test "search without query shows usage" {
  run nx search
  [ "$status" -eq 1 ]
  [[ "$output" == *"Usage: nx search"* ]]
}

@test "search calls nix search with query" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
echo "nix_args: $*"
STUB
  chmod +x "$TEST_DIR/bin/nix"
  # stub jq to pass through (search pipes through jq)
  cat >"$TEST_DIR/bin/jq" <<'STUB'
#!/bin/sh
cat
STUB
  chmod +x "$TEST_DIR/bin/jq"
  run nx search ripgrep
  [[ "$output" == *"nixpkgs"* ]]
  [[ "$output" == *"ripgrep"* ]]
}

@test "search passes multi-word query" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
echo "nix_args: $*"
STUB
  chmod +x "$TEST_DIR/bin/nix"
  cat >"$TEST_DIR/bin/jq" <<'STUB'
#!/bin/sh
cat
STUB
  chmod +x "$TEST_DIR/bin/jq"
  run nx search python web
  [[ "$output" == *"python web"* ]]
}

# -- gc / clean ---------------------------------------------------------------

@test "gc calls nix profile wipe-history and store gc" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
echo "$*" >> "$HOME/.nix_calls"
STUB
  chmod +x "$TEST_DIR/bin/nix"
  run nx gc
  [ "$status" -eq 0 ]
  grep -q 'profile wipe-history' "$HOME/.nix_calls"
  grep -q 'store gc' "$HOME/.nix_calls"
}

@test "clean is an alias for gc" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
echo "$*" >> "$HOME/.nix_calls"
STUB
  chmod +x "$TEST_DIR/bin/nix"
  run nx clean
  [ "$status" -eq 0 ]
  grep -q 'profile wipe-history' "$HOME/.nix_calls"
  grep -q 'store gc' "$HOME/.nix_calls"
}

@test "gc clears stale pwsh module-analysis cache files" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
exit 0
STUB
  chmod +x "$TEST_DIR/bin/nix"
  mkdir -p "$HOME/.cache/powershell"
  : >"$HOME/.cache/powershell/ModuleAnalysisCache-DEAD"
  : >"$HOME/.cache/powershell/StartupProfileData-Interactive"
  : >"$HOME/.cache/powershell/PowerShellGet" # unrelated, must be kept
  run nx gc
  [ "$status" -eq 0 ]
  [[ "$output" == *"Cleared"*"stale shell cache"* ]]
  [ ! -e "$HOME/.cache/powershell/ModuleAnalysisCache-DEAD" ]
  [ ! -e "$HOME/.cache/powershell/StartupProfileData-Interactive" ]
  [ -e "$HOME/.cache/powershell/PowerShellGet" ]
}

@test "gc is silent when no stale cache dirs exist" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
exit 0
STUB
  chmod +x "$TEST_DIR/bin/nix"
  [ ! -d "$HOME/.cache/powershell" ]
  [ ! -d "$HOME/.cache/oh-my-posh" ]
  run nx gc
  [ "$status" -eq 0 ]
  [[ "$output" != *"Cleared"* ]]
}

@test "upgrade clears stale pwsh module-analysis cache files" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
exit 0
STUB
  chmod +x "$TEST_DIR/bin/nix"
  mkdir -p "$HOME/.cache/powershell"
  : >"$HOME/.cache/powershell/ModuleAnalysisCache-CAFE"
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"Cleared"*"stale shell cache"* ]]
  [ ! -e "$HOME/.cache/powershell/ModuleAnalysisCache-CAFE" ]
}

# oh-my-posh init cache: keyed on (config, shell) NOT binary version, so a
# `nix profile upgrade` + `nix store gc` leaves the cached file pointing at
# a deleted /nix/store/<old-hash>-oh-my-posh-<ver>/bin/oh-my-posh. The bash
# and pwsh init files embed that absolute path; the zsh init does not.
@test "gc clears stale oh-my-posh bash init cache" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
exit 0
STUB
  chmod +x "$TEST_DIR/bin/nix"
  mkdir -p "$HOME/.cache/oh-my-posh"
  printf 'eval "$(/nix/store/deadbeef-oh-my-posh-29.13.1/bin/oh-my-posh prompt)"\n' \
    >"$HOME/.cache/oh-my-posh/init.3817110293992286020.sh"
  run nx gc
  [ "$status" -eq 0 ]
  [[ "$output" == *"Cleared"*"stale shell cache"* ]]
  [ ! -e "$HOME/.cache/oh-my-posh/init.3817110293992286020.sh" ]
}

@test "gc clears stale oh-my-posh pwsh init cache" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
exit 0
STUB
  chmod +x "$TEST_DIR/bin/nix"
  mkdir -p "$HOME/.cache/oh-my-posh"
  : >"$HOME/.cache/oh-my-posh/init.123.ps1"
  run nx gc
  [ "$status" -eq 0 ]
  [ ! -e "$HOME/.cache/oh-my-posh/init.123.ps1" ]
}

# zsh's init.<hash>.zsh does not embed the binary path - must NOT be swept.
# Also, segment caches (*.omp.cache) and the readme are unrelated.
@test "gc preserves zsh init and unrelated oh-my-posh files" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
exit 0
STUB
  chmod +x "$TEST_DIR/bin/nix"
  mkdir -p "$HOME/.cache/oh-my-posh"
  : >"$HOME/.cache/oh-my-posh/init.42.zsh"
  : >"$HOME/.cache/oh-my-posh/segment-1234.omp.cache"
  : >"$HOME/.cache/oh-my-posh/notes.txt"
  run nx gc
  [ "$status" -eq 0 ]
  [ -e "$HOME/.cache/oh-my-posh/init.42.zsh" ]
  [ -e "$HOME/.cache/oh-my-posh/segment-1234.omp.cache" ]
  [ -e "$HOME/.cache/oh-my-posh/notes.txt" ]
}

@test "upgrade clears stale oh-my-posh init caches" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
exit 0
STUB
  chmod +x "$TEST_DIR/bin/nix"
  mkdir -p "$HOME/.cache/oh-my-posh"
  : >"$HOME/.cache/oh-my-posh/init.aaa.sh"
  : >"$HOME/.cache/oh-my-posh/init.bbb.ps1"
  : >"$HOME/.cache/oh-my-posh/init.ccc.zsh"
  run nx upgrade
  [ "$status" -eq 0 ]
  [[ "$output" == *"Cleared"*"stale shell cache"* ]]
  [ ! -e "$HOME/.cache/oh-my-posh/init.aaa.sh" ]
  [ ! -e "$HOME/.cache/oh-my-posh/init.bbb.ps1" ]
  [ -e "$HOME/.cache/oh-my-posh/init.ccc.zsh" ]
}

# -- prune --------------------------------------------------------------------

@test "prune removes stale entries" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
if [ "$1" = "profile" ] && [ "$2" = "list" ]; then
  cat <<'JSON'
{"elements":{"nix-env":{},"stale-pkg":{}}}
JSON
elif [ "$1" = "profile" ] && [ "$2" = "remove" ]; then
  echo "removed $3"
fi
STUB
  chmod +x "$TEST_DIR/bin/nix"
  run nx prune
  [ "$status" -eq 0 ]
  [[ "$output" == *"stale-pkg"* ]]
  [[ "$output" == *"removed"* ]]
}

@test "prune reports no stale entries" {
  cat >"$TEST_DIR/bin/nix" <<'STUB'
#!/bin/sh
cat <<'JSON'
{"elements":{"nix-env":{}}}
JSON
STUB
  chmod +x "$TEST_DIR/bin/nix"
  run nx prune
  [ "$status" -eq 0 ]
  [[ "$output" == *"No stale"* ]]
}

@test "prune fails on profile list error" {
  printf '#!/bin/sh\nexit 1\n' >"$TEST_DIR/bin/nix"
  chmod +x "$TEST_DIR/bin/nix"
  run nx prune
  [ "$status" -eq 1 ]
  [[ "$output" == *"Failed"* ]]
}

# -- version ------------------------------------------------------------------

@test "version shows provenance from install.json" {
  mkdir -p "$HOME/.config/dev-env"
  cat >"$HOME/.config/dev-env/install.json" <<'EOF'
{
  "entry_point": "nix",
  "version": "1.0.0",
  "source": "git",
  "source_ref": "abc123def456789",
  "scopes": ["shell", "python"],
  "installed_at": "2026-04-25T12:00:00Z",
  "mode": "install",
  "status": "success",
  "phase": "done",
  "platform": "Linux",
  "arch": "x86_64",
  "nix_version": "nix 2.28.0",
  "error": "",
  "allow_unfree": false,
  "installed_by": "testuser",
  "shell": "/bin/bash"
}
EOF
  run nx version
  [ "$status" -eq 0 ]
  [[ "$output" == *"1.0.0"* ]]
  [[ "$output" == *"git"* ]]
  [[ "$output" == *"shell, python"* ]]
}

@test "version without install.json shows warning" {
  run nx version
  [ "$status" -eq 0 ]
  [[ "$output" == *"No install record"* ]]
}

@test "version shows Bash: line when install.json has bash_version" {
  mkdir -p "$HOME/.config/dev-env"
  cat >"$HOME/.config/dev-env/install.json" <<'EOF'
{
  "entry_point": "nix",
  "version": "1.0.0",
  "source": "git",
  "scopes": ["shell"],
  "installed_at": "2026-04-25T12:00:00Z",
  "mode": "install",
  "status": "success",
  "phase": "done",
  "platform": "Linux",
  "arch": "x86_64",
  "bash_version": "3.2"
}
EOF
  run nx version
  [ "$status" -eq 0 ]
  [[ "$output" == *"Bash:"* ]]
  [[ "$output" == *"3.2"* ]]
}

@test "version omits Bash: line when install.json lacks bash_version" {
  mkdir -p "$HOME/.config/dev-env"
  cat >"$HOME/.config/dev-env/install.json" <<'EOF'
{
  "entry_point": "nix",
  "version": "1.0.0",
  "source": "git",
  "scopes": ["shell"],
  "installed_at": "2026-04-25T12:00:00Z",
  "mode": "install",
  "status": "success",
  "phase": "done",
  "platform": "Linux",
  "arch": "x86_64"
}
EOF
  run nx version
  [ "$status" -eq 0 ]
  [[ "$output" != *"Bash:"* ]]
}

@test "version without jq cats raw JSON" {
  mkdir -p "$HOME/.config/dev-env"
  printf '{"version":"1.0.0","source":"git"}\n' >"$HOME/.config/dev-env/install.json"
  # hide jq by overriding PATH with a dir that has everything except jq
  local nojq_dir="$TEST_DIR/nojq"
  mkdir -p "$nojq_dir"
  local cmd real
  for cmd in nix cat sed grep printf date id uname tr; do
    real="$(builtin command -v "$cmd" 2>/dev/null)" || continue
    ln -sf "$real" "$nojq_dir/$cmd"
  done
  ln -sf "$TEST_DIR/bin/nix" "$nojq_dir/nix"
  PATH="$nojq_dir" run nx version
  [ "$status" -eq 0 ]
  [[ "$output" == *'"version":"1.0.0"'* ]]
}

# -- list ---------------------------------------------------------------------

@test "list shows scoped and extra packages" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [
    "shell"
  ];
}
EOF
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [
  git
]
EOF
  cat >"$ENV_DIR/scopes/shell.nix" <<'EOF'
{ pkgs }: with pkgs; [
  fzf
  bat
]
EOF
  printf 'httpie\n' | _nx_write_pkgs
  run nx list
  [ "$status" -eq 0 ]
  [[ "$output" == *"git"* ]]
  [[ "$output" == *"fzf"* ]]
  [[ "$output" == *"bat"* ]]
  [[ "$output" == *"httpie"* ]]
  [[ "$output" == *"(base)"* ]]
  [[ "$output" == *"(shell)"* ]]
  [[ "$output" == *"(extra)"* ]]
}

@test "list shows empty message when no packages" {
  run nx list
  [ "$status" -eq 0 ]
  [[ "$output" == *"No packages installed"* ]]
}

@test "list deduplicates packages across sources" {
  cat >"$ENV_DIR/config.nix" <<'EOF'
{
  isInit = false;
  scopes = [ "shell" ];
}
EOF
  cat >"$ENV_DIR/scopes/base.nix" <<'EOF'
{ pkgs }: with pkgs; [
  git
]
EOF
  cat >"$ENV_DIR/scopes/shell.nix" <<'EOF'
{ pkgs }: with pkgs; [
  fzf
]
EOF
  printf 'fzf\n' | _nx_write_pkgs
  run nx list
  [ "$status" -eq 0 ]
  local count
  count="$(echo "$output" | grep -c 'fzf')"
  [ "$count" -eq 1 ]
}

# -- overlay ------------------------------------------------------------------

@test "overlay reports no subscriptions and points at browse" {
  run nx overlay
  [ "$status" -eq 0 ]
  [[ "$output" == *"No overlay subscriptions"*"nx overlay browse"* ]]
}

# -- scope edge cases ---------------------------------------------------------

@test "scope remove fails without config.nix" {
  rm -f "$ENV_DIR/config.nix"
  run nx scope remove shell
  [ "$status" -eq 1 ]
  [[ "$output" == *"No nix-env config"* ]]
}

@test "scope show without args shows usage" {
  run nx scope show
  [ "$status" -eq 1 ]
  [[ "$output" == *"Usage: nx scope show"* ]]
}

# -- _nx_read_install_field ---------------------------------------------------

@test "read_install_field reads field with jq" {
  if ! command -v jq &>/dev/null; then
    skip "jq not available"
  fi
  mkdir -p "$HOME/.config/dev-env"
  cat >"$HOME/.config/dev-env/install.json" <<'EOF'
{
  "repo_path": "/home/user/envy-nx",
  "repo_url": "https://github.com/szymonos/envy-nx.git",
  "version": "1.0.0"
}
EOF
  run _nx_read_install_field repo_path
  [ "$status" -eq 0 ]
  [ "$output" = "/home/user/envy-nx" ]

  run _nx_read_install_field repo_url
  [ "$status" -eq 0 ]
  [ "$output" = "https://github.com/szymonos/envy-nx.git" ]
}

@test "read_install_field falls back to sed without jq" {
  mkdir -p "$HOME/.config/dev-env"
  cat >"$HOME/.config/dev-env/install.json" <<'EOF'
{
  "repo_path": "/tmp/my-repo",
  "repo_url": "https://github.com/example/repo.git"
}
EOF
  local nojq_dir="$TEST_DIR/nojq"
  mkdir -p "$nojq_dir"
  local cmd real
  for cmd in nix cat sed grep head printf; do
    real="$(builtin command -v "$cmd" 2>/dev/null)" || continue
    ln -sf "$real" "$nojq_dir/$cmd"
  done
  ln -sf "$TEST_DIR/bin/nix" "$nojq_dir/nix"
  PATH="$nojq_dir" run _nx_read_install_field repo_path
  [ "$status" -eq 0 ]
  [ "$output" = "/tmp/my-repo" ]
}

@test "read_install_field returns empty when file missing" {
  run _nx_read_install_field repo_path
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "read_install_field returns empty for missing field" {
  if ! command -v jq &>/dev/null; then
    skip "jq not available"
  fi
  mkdir -p "$HOME/.config/dev-env"
  printf '{"version":"1.0.0"}\n' >"$HOME/.config/dev-env/install.json"
  run _nx_read_install_field repo_path
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# -- _nx_self_sync ------------------------------------------------------------

@test "self_sync delegates to nix/setup.sh --skip-repo-update --sync-only" {
  # _nx_self_sync no longer copies files itself - it execs the latest
  # nix/setup.sh so the LATEST phase_bootstrap_sync_env_dir determines
  # the file list (cross-major upgrade safety). Stub setup.sh to record
  # its invocation args + cwd, then assert the delegation contract.
  local fake_repo="$TEST_DIR/fake-repo"
  mkdir -p "$fake_repo/nix"
  printf '#!/usr/bin/env bash\nprintf "stub-setup args=%%s pwd=%%s\\n" "$*" "$PWD"\n' \
    >"$fake_repo/nix/setup.sh"
  chmod +x "$fake_repo/nix/setup.sh"

  run _nx_self_sync "$fake_repo"
  [ "$status" -eq 0 ]
  [[ "$output" == *"stub-setup args=--skip-repo-update --sync-only"* ]]
}

@test "self_sync errors when nix/setup.sh is missing or not executable" {
  local fake_repo="$TEST_DIR/empty-repo"
  mkdir -p "$fake_repo"

  run _nx_self_sync "$fake_repo"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nx self sync"* ]]
  [[ "$output" == *"setup.sh not found"* ]]
}

# -- nx help includes setup and self ------------------------------------------

@test "nx help shows setup and self commands" {
  run nx help
  [ "$status" -eq 0 ]
  [[ "$output" == *"setup"* ]]
  [[ "$output" == *"self"* ]]
  [[ "$output" == *"nix/setup.sh"* ]]
  [[ "$output" == *"source repository"* ]]
}

# -- nx self help -------------------------------------------------------------

@test "nx self help shows usage" {
  run nx self help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: nx self"* ]]
  [[ "$output" == *"update"* ]]
  [[ "$output" == *"path"* ]]
  [[ "$output" == *"--force"* ]]
}

@test "nx self without subcommand shows help" {
  run nx self
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: nx self"* ]]
}

# -- nx self path -------------------------------------------------------------

@test "self path prints repo path from install.json" {
  mkdir -p "$HOME/.config/dev-env"
  printf '{"repo_path": "/home/user/envy-nx"}\n' >"$HOME/.config/dev-env/install.json"
  run nx self path
  [ "$status" -eq 0 ]
  [ "$output" = "/home/user/envy-nx" ]
}

@test "self path fails when no repo path recorded" {
  run nx self path
  [ "$status" -eq 1 ]
  [[ "$output" == *"No repo path"* ]]
}

@test "self path fails with empty repo_path field" {
  mkdir -p "$HOME/.config/dev-env"
  printf '{"repo_path": ""}\n' >"$HOME/.config/dev-env/install.json"
  run nx self path
  [ "$status" -eq 1 ]
  [[ "$output" == *"No repo path"* ]]
}

# -- nx self update -----------------------------------------------------------

@test "self update fails when repo not found" {
  mkdir -p "$HOME/.config/dev-env"
  printf '{"repo_path": "/nonexistent/path"}\n' >"$HOME/.config/dev-env/install.json"
  run nx self update
  [ "$status" -eq 1 ]
  [[ "$output" == *"Repo not found"* ]]
  [[ "$output" == *"nx setup"* ]]
}

@test "self update fails when no repo path set" {
  run nx self update
  [ "$status" -eq 1 ]
  [[ "$output" == *"Repo not found"* ]]
}

# A clean clone tracking a bare origin, recorded as the install's repo_path,
# with nix/setup.sh stubbed to echo its args and exit with $1.
_self_update_repo() {
  local bare_repo="$TEST_DIR/bare.git"
  git init --bare "$bare_repo" >/dev/null 2>&1
  local seed_repo="$TEST_DIR/seed"
  git clone "$bare_repo" "$seed_repo" >/dev/null 2>&1
  git -C "$seed_repo" config user.email "test@test.com"
  git -C "$seed_repo" config user.name "Test"
  printf 'initial\n' >"$seed_repo/file.txt"
  git -C "$seed_repo" add file.txt
  git -C "$seed_repo" commit -m "init" >/dev/null 2>&1
  git -C "$seed_repo" push >/dev/null 2>&1
  local git_repo="$TEST_DIR/git-repo"
  git clone "$bare_repo" "$git_repo" >/dev/null 2>&1
  git -C "$git_repo" config user.email "test@test.com"
  git -C "$git_repo" config user.name "Test"
  mkdir -p "$git_repo/nix"
  printf '#!/usr/bin/env bash\necho "SETUP_RAN $*"\nexit %s\n' "$1" >"$git_repo/nix/setup.sh"
  chmod +x "$git_repo/nix/setup.sh"

  mkdir -p "$HOME/.config/dev-env"
  printf '{"repo_path": "%s"}\n' "$git_repo" >"$HOME/.config/dev-env/install.json"
}

@test "self update git pull succeeds on clean repo" {
  _self_update_repo 0
  run nx self update
  [ "$status" -eq 0 ]
  [[ "$output" == *"Updated"* ]]
  [[ "$output" == *"SETUP_RAN --skip-repo-update --sync-only"* ]]
}

@test "self update fails when the sync fails" {
  _self_update_repo 3
  run nx self update
  [ "$status" -eq 3 ]
}

@test "self update --force resets to origin" {
  local bare_repo="$TEST_DIR/bare2.git"
  git init --bare "$bare_repo" >/dev/null 2>&1
  local seed_repo="$TEST_DIR/seed2"
  git clone "$bare_repo" "$seed_repo" >/dev/null 2>&1
  git -C "$seed_repo" config user.email "test@test.com"
  git -C "$seed_repo" config user.name "Test"
  printf 'initial\n' >"$seed_repo/file.txt"
  git -C "$seed_repo" add file.txt
  git -C "$seed_repo" commit -m "init" >/dev/null 2>&1
  git -C "$seed_repo" push >/dev/null 2>&1
  local git_repo="$TEST_DIR/git-repo2"
  git clone "$bare_repo" "$git_repo" >/dev/null 2>&1
  git -C "$git_repo" config user.email "test@test.com"
  git -C "$git_repo" config user.name "Test"
  mkdir -p "$git_repo/nix"
  printf '#!/usr/bin/env bash\necho "SETUP_RAN $*"\n' >"$git_repo/nix/setup.sh"
  chmod +x "$git_repo/nix/setup.sh"

  mkdir -p "$HOME/.config/dev-env"
  printf '{"repo_path": "%s"}\n' "$git_repo" >"$HOME/.config/dev-env/install.json"

  run nx self update --force
  [ "$status" -eq 0 ]
  [[ "$output" == *"Force-updated"* ]]
  [[ "$output" == *"SETUP_RAN --skip-repo-update --sync-only"* ]]
}

# -- nx setup -----------------------------------------------------------------

@test "setup runs setup.sh from install.json:repo_path when valid" {
  local fake_repo="$TEST_DIR/setup-repo"
  mkdir -p "$fake_repo/nix"
  # Stub echoes its own location so the test can verify which setup.sh ran.
  # Previously we relied on _nx_lifecycle_setup printing
  # `>> Running setup from <path>`, but that print was removed in 1.6.0
  # to avoid duplicating the new phase_bootstrap_print_banner output (the
  # real setup.sh emits the path; stubs need to do it themselves).
  printf '#!/bin/sh\necho "SETUP_RAN $* (from %s/nix/setup.sh)"\n' "$fake_repo" >"$fake_repo/nix/setup.sh"
  chmod +x "$fake_repo/nix/setup.sh"
  mkdir -p "$HOME/.config/dev-env"
  printf '{"repo_path": "%s"}\n' "$fake_repo" >"$HOME/.config/dev-env/install.json"

  run nx setup --shell --python
  [ "$status" -eq 0 ]
  [[ "$output" == *"SETUP_RAN --shell --python"* ]]
  [[ "$output" == *"$fake_repo"* ]]
}

@test "setup falls back to canonical clone when install.json:repo_path is unset" {
  local canonical="$HOME/source/repos/szymonos/envy-nx"
  mkdir -p "$canonical/nix"
  # See note in test 87 above re: stub echoing its own location.
  printf '#!/bin/sh\necho "SETUP_RAN_CANONICAL (from %s/nix/setup.sh)"\n' "$canonical" >"$canonical/nix/setup.sh"
  chmod +x "$canonical/nix/setup.sh"

  run nx setup
  [ "$status" -eq 0 ]
  [[ "$output" == *"SETUP_RAN_CANONICAL"* ]]
  [[ "$output" == *"$canonical"* ]]
}

@test "setup falls back to canonical with notice when install.json:repo_path is stale" {
  local canonical="$HOME/source/repos/szymonos/envy-nx"
  mkdir -p "$canonical/nix"
  printf '#!/bin/sh\necho "SETUP_RAN"\n' >"$canonical/nix/setup.sh"
  chmod +x "$canonical/nix/setup.sh"
  mkdir -p "$HOME/.config/dev-env"
  printf '{"repo_path": "/nonexistent/stale/path"}\n' >"$HOME/.config/dev-env/install.json"

  run nx setup
  [ "$status" -eq 0 ]
  [[ "$output" == *"falling back"* ]]
  [[ "$output" == *"/nonexistent/stale/path"* ]]
  [[ "$output" == *"$canonical"* ]]
}

# -- nx version with repo_path -----------------------------------------------

@test "version shows repo path when present" {
  if ! command -v jq &>/dev/null; then
    skip "jq not available"
  fi
  mkdir -p "$HOME/.config/dev-env"
  cat >"$HOME/.config/dev-env/install.json" <<'EOF'
{
  "entry_point": "nix",
  "version": "1.0.0",
  "source": "git",
  "source_ref": "abc123",
  "repo_path": "/home/user/envy-nx",
  "scopes": ["shell"],
  "installed_at": "2026-04-25T12:00:00Z",
  "mode": "install",
  "status": "success",
  "phase": "done",
  "platform": "Linux",
  "arch": "x86_64",
  "nix_version": "nix 2.28.0",
  "error": "",
  "allow_unfree": false,
  "installed_by": "testuser",
  "shell": "/bin/bash"
}
EOF
  run nx version
  [ "$status" -eq 0 ]
  [[ "$output" == *"Repo:"* ]]
  [[ "$output" == *"/home/user/envy-nx"* ]]
}

@test "profile regenerate exports the nix playwright browsers only when installed" {
  run nx profile regenerate --dry-run --shell bash
  [ "$status" -eq 0 ]
  [[ "$output" != *"PLAYWRIGHT_BROWSERS_PATH"* ]]
  mkdir -p "$HOME/.nix-profile/share/playwright-browsers"
  local sh
  for sh in bash zsh; do
    run nx profile regenerate --dry-run --shell "$sh"
    [ "$status" -eq 0 ]
    [[ "$output" == *'export PLAYWRIGHT_BROWSERS_PATH="$HOME/.nix-profile/share/playwright-browsers"'* ]] ||
      fail "$sh: missing browsers path: $output"
    [[ "$output" == *"export PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS=true"* ]]
  done
}
