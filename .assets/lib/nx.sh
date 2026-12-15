#!/usr/bin/env bash
: '
.assets/lib/nx.sh
# standalone execution
bash .assets/lib/nx.sh help
bash .assets/lib/nx.sh scope list
bash .assets/lib/nx.sh version
# sourced mode (for testing / bash wrapper)
source .assets/lib/nx.sh
nx_main help
'

# nx CLI entry point. Defines the shared helpers that every verb family
# needs (read/write packages, apply nix-profile changes, list scopes,
# locate sibling library files), then sources the four verb-family files
# and dispatches `nx <verb>` to `_nx_<family>_<verb>`.
#
# Family layout (all in the same directory as nx.sh, both at dev time and
# after `phase_bootstrap_sync_env_dir` copies them to ~/.config/nix-env/):
#   nx_pkg.sh        search / install / remove / upgrade / list / prune / gc / rollback
#   nx_scope.sh      scope / overlay / pin
#   nx_profile.sh    profile + managed-block rendering (also called from profiles.sh)
#   nx_lifecycle.sh  setup / self / doctor / version / help

# Constants
_NX_ENV_DIR="$HOME/.config/nix-env"
_NX_PKG_FILE="$_NX_ENV_DIR/packages.nix"
_NX_INSTALL_JSON="$HOME/.config/dev-env/install.json"
_NX_DEFAULT_REPO_URL="https://github.com/szymonos/envy-nx.git"

# --- Shared helpers ---

function _nx_read_pkgs() {
  [ -f "$_NX_PKG_FILE" ] && sed -n 's/^[[:space:]]*"\([^"]*\)".*/\1/p' "$_NX_PKG_FILE"
}

function _nx_write_pkgs() {
  local tmp
  tmp="$(mktemp)"
  printf '[\n' >"$tmp"
  sort -u | while IFS= read -r name; do
    [ -n "$name" ] && printf '  "%s"\n' "$name" >>"$tmp"
  done
  printf ']\n' >>"$tmp"
  # `command` bypasses any user `alias mv='mv -i'` shadow that would prompt
  # and hang the rebuild (this file is sourced into the interactive shell).
  command mv "$tmp" "$_NX_PKG_FILE"
}

function _nx_apply() {
  printf "\e[96mapplying changes...\e[0m\n"
  nix profile upgrade nix-env || {
    printf "\e[31mnix profile upgrade failed\e[0m\n" >&2
    return 1
  }
  printf "\e[32mdone.\e[0m\n"
}

# Snapshot the current packages.nix to an adjacent temp file so a failed or
# interrupted apply can roll it back. stdout: backup path ("" if no file yet,
# in which case rollback means "remove packages.nix"). Same-directory temp so
# the rollback mv is atomic (same filesystem).
#
# Exit status is the safety contract: 0 means "safe to proceed" (either no file
# to back up, or the backup was made), non-zero means "backup FAILED while the
# manifest exists". Callers MUST abort on non-zero and NOT mutate packages.nix -
# otherwise a later rollback would see an empty backup path, interpret it as
# "file was absent", and rm the user's real manifest. mktemp/cp failures clean
# up any partial temp and return 1 rather than masquerading as the no-file case.
function _nx_backup_pkgs() {
  [ -f "$_NX_PKG_FILE" ] || return 0
  local _b
  _b="$(mktemp "${_NX_PKG_FILE}.bak.XXXXXX")" || return 1
  if ! command cp "$_NX_PKG_FILE" "$_b"; then
    command rm -f "$_b"
    return 1
  fi
  printf '%s\n' "$_b"
}

# Restore packages.nix from a backup made by _nx_backup_pkgs. Empty/missing
# backup means the file did not exist before the aborted change -> remove it.
# `command` bypasses any user `alias mv/rm` shadow (this file is sourced into
# the interactive shell), matching _nx_write_pkgs.
function _nx_restore_pkgs() {
  if [ -n "${1:-}" ] && [ -f "$1" ]; then
    command mv "$1" "$_NX_PKG_FILE"
  else
    command rm -f "$_NX_PKG_FILE"
  fi
}

# Transactional apply: packages.nix is committed to disk BEFORE the slow,
# cancellable `nix profile upgrade`, so a Ctrl-C or a build failure (e.g. a
# name-valid but unbuildable package - `nix install` validates the name exists
# in nixpkgs, not that it builds) would otherwise leave packages.nix listing a
# package the profile never got. flake.nix rebuilds the whole buildEnv from
# packages.nix, so every later `nx upgrade` / `nix/setup.sh` would then re-hit
# the same failure until the name is removed by hand. Roll the manifest back on
# either signal or non-zero apply so the declared state matches the profile.
#
# $1 is the backup path from _nx_backup_pkgs. On success the backup is removed.
function _nx_apply_or_rollback() {
  local _backup="${1:-}"
  # Run-once guard. A signal (Ctrl-C) delivered while _nx_apply is on the stack
  # runs the trap, but in bash `return` from a trap fired during a nested call
  # does NOT reliably abort this function - the post-`if` failure branch below
  # can still execute. Both paths gate on _rolled so the rollback and its
  # message happen exactly once, and the failure branch never re-runs
  # _nx_restore_pkgs against an already-moved backup (which would rm the file).
  local _rolled=0 _interrupted=0
  # Single-quoted: $_backup / $_rolled resolve when the signal fires, in this
  # function's dynamic scope (the locals are live because _nx_apply is on the
  # stack), not at trap-install time. Reset to default after; an interactive
  # shell effectively never has a user INT/TERM handler worth preserving.
  # _interrupted records that a signal fired: in bash the trap's own `return 130`
  # does not reliably abort this function in the nested-call case, so the
  # fall-through below returns 130 (128+SIGINT) explicitly instead of the
  # plain-failure 1. (zsh returns from the trap directly with rc 0 - a cosmetic
  # exit-code difference; the rollback itself is correct in both shells.)
  trap '[ "$_rolled" = 1 ] || { _rolled=1; _nx_restore_pkgs "$_backup"; printf "\e[33mrolled back %s (interrupted before apply finished)\e[0m\n" "$_NX_PKG_FILE" >&2; }; _interrupted=1; trap - INT TERM; return 130' INT TERM
  if _nx_apply; then
    trap - INT TERM
    [ -n "$_backup" ] && command rm -f "$_backup"
    return 0
  fi
  trap - INT TERM
  if [ "$_rolled" != 1 ]; then
    _rolled=1
    _nx_restore_pkgs "$_backup"
    printf "\e[33mrolled back %s (apply failed - declared state kept in sync with the profile)\e[0m\n" "$_NX_PKG_FILE" >&2
  fi
  [ "$_interrupted" = 1 ] && return 130
  return 1
}

# Clear caches that embed absolute /nix/store/<hash>-<pkg>/... paths and go
# stale after `nix profile upgrade` + `nix store gc` GCs the old store path:
#
#   ~/.cache/powershell/ModuleAnalysisCache-*    pwsh module analysis cache
#   ~/.cache/powershell/StartupProfileData-*     pwsh startup profile data
#   ~/.cache/oh-my-posh/init.<hash>.sh           bash prompt init (embeds binary path)
#   ~/.cache/oh-my-posh/init.<hash>.ps1          pwsh prompt init (embeds binary path)
#
# All are pure caches (regenerate on next shell launch). Without sweeping:
#   - pwsh `Install-PSResource` and other PSResourceGet operations crash with
#     "Could not find a part of the path .../Modules/PSReadLine/<ver>/...".
#   - bash/pwsh prompts error at every command with
#     "bash: /nix/store/<old-hash>-oh-my-posh-<ver>/bin/oh-my-posh: No such file
#     or directory" because oh-my-posh's `init <shell>` keys the cache on
#     (config, shell) only (NOT binary version) and emits a one-liner that
#     sources the cached file embedding the now-deleted store path.
#
# zsh init (init.<hash>.zsh) does not embed the binary path - safe to keep.
function _nx_clear_stale_caches() {
  local _cleared=0 _f
  local _pwsh_dir="$HOME/.cache/powershell"
  local _omp_dir="$HOME/.cache/oh-my-posh"
  if [ -d "$_pwsh_dir" ]; then
    while IFS= read -r _f; do
      [ -n "$_f" ] || continue
      rm -f "$_f" && _cleared=$((_cleared + 1))
    done < <(find "$_pwsh_dir" -maxdepth 1 -type f \( -name 'ModuleAnalysisCache-*' -o -name 'StartupProfileData-*' \) 2>/dev/null)
  fi
  if [ -d "$_omp_dir" ]; then
    while IFS= read -r _f; do
      [ -n "$_f" ] || continue
      rm -f "$_f" && _cleared=$((_cleared + 1))
    done < <(find "$_omp_dir" -maxdepth 1 -type f \( -name 'init.*.sh' -o -name 'init.*.ps1' \) 2>/dev/null)
  fi
  [ "$_cleared" -gt 0 ] &&
    printf "\e[90mCleared %d stale shell cache file(s) (regenerates on next shell launch).\e[0m\n" "$_cleared"
  return 0
}

function _nx_validate_pkg() {
  nix eval "nixpkgs#${1}.name" &>/dev/null
}

# Batch-validate package names against the locked nixpkgs rev from flake.lock.
# Uses a single `nix eval` invocation instead of one per package, and evaluates
# the same nixpkgs rev that `nix profile upgrade nix-env` will use (so the Nix
# store cache is shared and cold-cache validation drops from minutes to seconds).
# stdout: one valid package name per line.
function _nx_validate_pkgs() {
  [ $# -eq 0 ] && return 0
  local locked_rev nix_system nix_list="" p
  locked_rev="$(jq -r '.nodes.nixpkgs.locked.rev' "$_NX_ENV_DIR/flake.lock" 2>/dev/null)" || locked_rev=""
  if [ -z "$locked_rev" ] || [ "$locked_rev" = "null" ]; then
    for p in "$@"; do _nx_validate_pkg "$p" && printf '%s\n' "$p"; done
    return
  fi
  local uname_m uname_s arch os
  uname_m="$(uname -m)"
  uname_s="$(uname -s)"
  case "$uname_m" in x86_64) arch="x86_64" ;; aarch64 | arm64) arch="aarch64" ;; *) arch="$uname_m" ;; esac
  case "$uname_s" in Linux) os="linux" ;; Darwin) os="darwin" ;; *) os="$uname_s" ;; esac
  nix_system="${arch}-${os}"
  for p in "$@"; do nix_list="$nix_list \"$p\""; done
  nix eval --json "github:nixos/nixpkgs/$locked_rev#legacyPackages.$nix_system" \
    --apply "pkgs: builtins.filter (n: builtins.hasAttr n pkgs) [$nix_list ]" 2>/dev/null |
    jq -r '.[]'
}

function _nx_scope_pkgs() {
  local file="$1"
  [ -f "$file" ] || return 0
  sed -n '/\[/,/\]/{
    s/^[[:space:]]*\([a-zA-Z][a-zA-Z0-9_-]*\).*/\1/p
  }' "$file"
}

function _nx_scopes() {
  local config_nix="$_NX_ENV_DIR/config.nix"
  [ -f "$config_nix" ] || return 0
  sed -n '/scopes[[:space:]]*=[[:space:]]*\[/,/\]/{
    s/^[[:space:]]*"\([^"]*\)".*/\1/p
  }' "$config_nix"
}

function _nx_is_init() {
  local config_nix="$_NX_ENV_DIR/config.nix"
  [ -f "$config_nix" ] || {
    echo "false"
    return
  }
  sed -n -E 's/^[[:space:]]*isInit[[:space:]]*=[[:space:]]*(true|false).*/\1/p' "$config_nix"
}

function _nx_all_scope_pkgs() {
  local scopes_dir="$_NX_ENV_DIR/scopes"
  [ -d "$scopes_dir" ] || return 0
  local pkg
  while IFS= read -r pkg; do
    [ -n "$pkg" ] && printf '%s\t%s\n' "$pkg" "base"
  done < <(_nx_scope_pkgs "$scopes_dir/base.nix")
  if [ "$(_nx_is_init)" = "true" ]; then
    while IFS= read -r pkg; do
      [ -n "$pkg" ] && printf '%s\t%s\n' "$pkg" "base_init"
    done < <(_nx_scope_pkgs "$scopes_dir/base_init.nix")
  fi
  local scopes s
  scopes="$(_nx_scopes)"
  if [ -n "$scopes" ]; then
    while IFS= read -r s; do
      while IFS= read -r pkg; do
        [ -n "$pkg" ] && printf '%s\t%s\n' "$pkg" "$s"
      done < <(_nx_scope_pkgs "$(_nx_ov_scope_file "$_NX_ENV_DIR" "$s")")
    done <<<"$scopes"
  fi
}

# Filter user-supplied package names by whether they are claimed by a
# managed scope. Args after $1 are the package names; $1 is the action
# verb ("install" or "remove") which only changes the wording of the
# stderr message ("already installed in scope X" vs "managed by scope X").
#
# stdout: one un-managed pkg per line (the args that passed the filter).
# stderr: one warning per scope-managed pkg.
#
# Closes FU-001 (the inline-filter test-isolation problem from the
# 2026-05-09 test-quality cycle): tests can drive this helper directly
# with a stubbed `_nx_all_scope_pkgs` instead of needing the full verb
# wrapper. Subsumes F-005's request for an `_nx_lookup_pkg_scope` helper
# (the lookup is centralized here, single source of truth).
function _nx_filter_scope_args() {
  local action="$1"
  shift
  local scope_pkgs p in_scope
  scope_pkgs="$(_nx_all_scope_pkgs)"
  for p in "$@"; do
    # Match the pkg name as a literal field-1 string, not a regex.
    # nixpkgs names commonly contain regex metacharacters (`.`, `+`, `_`)
    # - e.g. `python3.11`, `gcc-c++`. Using `grep -m1 "^${p}\t"` would
    # let `python3` falsely match `python311` (and similar). awk with an
    # explicit tab field separator is regex-free and explicit about the
    # column-1 equality check.
    in_scope="$(printf '%s\n' "$scope_pkgs" | awk -F'\t' -v p="$p" '$1==p{print $2; exit}')"
    if [ -n "$in_scope" ]; then
      case "$action" in
      install)
        printf "\e[33m%s is already installed in scope '%s'\e[0m\n" "$p" "$in_scope" >&2
        ;;
      remove)
        printf "\e[33m%s is managed by scope '%s' - use: nx scope remove %s\e[0m\n" "$p" "$in_scope" "$in_scope" >&2
        ;;
      esac
    else
      printf '%s\n' "$p"
    fi
  done
}

function _nx_find_lib() {
  local name="$1"
  # NX_LIB_DIR is an explicit override - lets tests and dev iteration
  # point at .assets/lib/ in a repo checkout without copying files into
  # ~/.config/nix-env/. Wins over auto-discovery when set + readable.
  if [ -n "${NX_LIB_DIR:-}" ] && [ -f "$NX_LIB_DIR/$name" ]; then
    echo "$NX_LIB_DIR/$name"
    return 0
  fi
  local script_dir
  # BASH_SOURCE-based self-location with a zsh fallback: in zsh BASH_SOURCE[0]
  # is empty, the else branch falls through to the durable config dir.
  if [ -n "${BASH_SOURCE[0]:-}" ]; then
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  else
    script_dir="$HOME/.config/nix-env"
  fi
  local candidate
  for candidate in \
    "$script_dir/$name" \
    "$script_dir/../../.assets/lib/$name" \
    "$HOME/.config/nix-env/$name"; do
    if [ -f "$candidate" ]; then
      echo "$candidate"
      return 0
    fi
  done
  return 1
}

function _nx_read_install_field() {
  local field="$1"
  [ -f "$_NX_INSTALL_JSON" ] || return 0
  if type jq &>/dev/null; then
    jq -r ".$field // empty" "$_NX_INSTALL_JSON" 2>/dev/null
  else
    sed -n 's/.*"'"$field"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$_NX_INSTALL_JSON" | head -1
  fi
}

# --- Source verb-family files ---
# Family files live next to nx.sh both at dev time (.assets/lib/) and at
# runtime (~/.config/nix-env/, populated by phase_bootstrap_sync_env_dir).
# `_nx_find_lib` does the lookup with the same BASH_SOURCE/zsh fallback.
# nx_rev.sh carries no verbs but is loaded here because `nx upgrade` cannot
# resolve a revision without it, and silently falling back to nixpkgs-unstable
# HEAD would defeat the validated pin. nx_overlay.sh parses overlay
# subscription addresses, shared with the overlays setup phase.
#
# If any family file is missing the install is in a broken intermediate
# state (typically: cross-major upgrade where an old `_nx_self_sync` knew
# only about an older file list). Print actionable recovery instructions
# and replace `nx_main` with a stub that surfaces the same message on every
# subsequent invocation - cleaner than letting `nx <verb>` fall through to
# `command not found: _nx_<family>_<verb>`.
_nx_missing_families=""
for _nx_family in nx_pkg.sh nx_scope.sh nx_profile.sh nx_lifecycle.sh nx_rev.sh nx_overlay.sh; do
  _nx_family_path="$(_nx_find_lib "$_nx_family")" || {
    _nx_missing_families="$_nx_missing_families $_nx_family"
    continue
  }
  # shellcheck source=/dev/null
  source "$_nx_family_path"
done
if [ -n "$_nx_missing_families" ]; then
  _nx_repo_path="$(_nx_read_install_field repo_path)"
  printf "\e[31mnx: environment is incomplete - missing family file(s):%s\e[0m\n" "$_nx_missing_families" >&2
  printf "\e[31mthis usually means a cross-version upgrade left the install half-synced.\e[0m\n" >&2
  if [ -n "$_nx_repo_path" ] && [ -d "$_nx_repo_path/.git" ]; then
    printf "\e[33mrecover with:\e[0m bash %s/nix/setup.sh\n" "$_nx_repo_path" >&2
  else
    printf "\e[33mrecover with:\e[0m clone https://github.com/szymonos/envy-nx and run nix/setup.sh from the clone\n" >&2
  fi
  function nx_main() {
    printf "\e[31mnx is unusable - run the recovery command printed at shell startup, then exec \$SHELL\e[0m\n" >&2
    return 1
  }
  unset _nx_family _nx_family_path _nx_missing_families _nx_repo_path
  return 0 2>/dev/null || true
fi
unset _nx_family _nx_family_path _nx_missing_families

# --- Main dispatch ---

function nx_main() {
  local cmd="${1:-help}"
  shift 2>/dev/null || true
  # -h/--help anywhere after the verb prints that verb's help instead of
  # running it - several handlers ignore their arguments, so `nx gc --help`
  # would otherwise collect garbage. setup forwards it to nix/setup.sh.
  if [ "$cmd" != "setup" ]; then
    local _nx_arg
    for _nx_arg in "$@"; do
      case "$_nx_arg" in
      -h | --help)
        _nx_verb_help "$cmd" "${1:-}" && return 0
        break
        ;;
      esac
    done
  fi
  case "$cmd" in
  # >>> nx-main generated >>> (regenerate: python3 -m tests.hooks.gen_nx_completions)
  search) _nx_pkg_search "$@" ;;
  install | add) _nx_pkg_install "$@" ;;
  remove | uninstall) _nx_pkg_remove "$@" ;;
  upgrade | update) _nx_pkg_upgrade "$@" ;;
  rollback) _nx_pkg_rollback ;;
  list | ls) _nx_pkg_list ;;
  scope) _nx_scope_dispatch "$@" ;;
  overlay) _nx_overlay_dispatch "$@" ;;
  pin) _nx_pin_dispatch "$@" ;;
  profile) _nx_profile_dispatch "$@" ;;
  setup) _nx_lifecycle_setup "$@" ;;
  prompt) _nx_prompt_dispatch "$@" ;;
  self) _nx_self_dispatch "$@" ;;
  doctor) _nx_lifecycle_doctor "$@" ;;
  prune) _nx_pkg_prune ;;
  gc | clean) _nx_pkg_gc ;;
  version) _nx_lifecycle_version ;;
  help | -h | --help) _nx_lifecycle_help ;;
  *)
    printf "\e[31mUnknown command: %s\e[0m\n" "$cmd" >&2
    _nx_lifecycle_help
    return 1
    ;;
  # <<< nx-main generated <<<
  esac
}

# --- Execution guard ---
# In bash: fires when nx.sh is run as a script (not sourced).
# In zsh: BASH_SOURCE[0] is empty, comparison is false, nx_main is not auto-invoked.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  nx_main "$@"
fi
