# phase: bootstrap
# Root guard, path resolution, nix/jq detection, ENV_DIR sync, arg parsing.
# shellcheck disable=SC2034  # variables used by other phases
#
# Reads:  BASH_SOURCE (for path resolution), NX_CALLER_PWD
# Writes: SCRIPT_ROOT, NIX_ENV_VERSION, NIX_SRC, CONFIGURE_DIR, ENV_DIR,
#         CONFIG_NIX, omp_theme, starship_theme, unattended, update_modules,
#         upgrade_latest, quiet_summary, allow_unfree,
#         remove_scopes, any_scope, _scope_set, _cli_scope_set, overlay_args, _ir_skip, _ir_error,
#         NX_REEXECED

# Refresh the repo from upstream when behind. Skips silently when:
#   - NX_REEXECED is already set (we are the post-exec invocation; refresh
#     already ran in the parent process - guards against the pathological
#     loop where upstream still reports as behind after our reset)
#   - --skip-repo-update is in $@ (caller already refreshed the repo, e.g.
#     wsl_setup.ps1's Update-GitRepository, or developer iterating locally)
#   - SCRIPT_ROOT is not a git work tree (tarball install)
#   - git is unavailable
#   - no upstream tracking branch is configured (e.g. detached HEAD on CI)
#   - working tree has uncommitted changes (would be discarded by reset)
#   - HEAD has diverged from upstream (would discard local commits)
# Uses ls-remote as a cheap pre-check (one small network round-trip, no local
# writes) to skip the heavy `git fetch` when the remote tip already matches the
# local tracking ref - the common case on rerun. After a successful update,
# `exec`s the new setup.sh with the same args (instead of exiting and asking
# the user to re-run), so the user invocation completes in one go.
phase_bootstrap_refresh_repo() {
  [ -n "${NX_REEXECED:-}" ] && return 0
  local _arg
  for _arg in "$@"; do
    [ "$_arg" = "--skip-repo-update" ] && return 0
  done
  command -v git >/dev/null 2>&1 || return 0
  git -C "$SCRIPT_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0

  local upstream
  if ! upstream="$(git -C "$SCRIPT_ROOT" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null)"; then
    # rev-parse exits 128 when @{upstream} can't be resolved - either the
    # current branch has no upstream configured (detached HEAD, fresh local
    # branch -> nothing to do) or the remote-tracking ref is gone locally.
    # Reconstruct from branch config and let the ls-remote check below
    # decide between "ref gone locally but exists on origin" (regular
    # fetch path) vs "branch actually deleted from origin" (recovery).
    #
    # WATCHOUT: every `var="$(cmd)"` in this block needs `|| var=""` to
    # survive `set -e` in nix/setup.sh - a bare $(failing-cmd) propagates
    # the non-zero exit through the assignment and kills the script. The
    # GitHub Actions PR-merge checkout runs in detached HEAD, where every
    # `git config branch.HEAD.*` exits 1 (key not found); the unguarded
    # form took down all CI jobs at the bootstrap phase on the v1.10.4
    # cut. Detached HEAD has no branch to refresh against either way, so
    # the early `return 0` skips the rest of the function entirely.
    local _head_branch _branch_remote _branch_merge
    _head_branch="$(git -C "$SCRIPT_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null)" || _head_branch=""
    [ "$_head_branch" = "HEAD" ] && return 0
    _branch_remote="$(git -C "$SCRIPT_ROOT" config --get "branch.$_head_branch.remote" 2>/dev/null)" || _branch_remote=""
    _branch_merge="$(git -C "$SCRIPT_ROOT" config --get "branch.$_head_branch.merge" 2>/dev/null)" || _branch_merge=""
    [ -n "$_branch_remote" ] && [ -n "$_branch_merge" ] || return 0
    upstream="$_branch_remote/${_branch_merge#refs/heads/}"
  fi
  [ -n "$upstream" ] || return 0
  local remote="${upstream%%/*}"
  local branch="${upstream#*/}"

  local remote_sha local_sha
  remote_sha="$(git -C "$SCRIPT_ROOT" ls-remote --heads "$remote" "$branch" 2>/dev/null | awk 'NR==1{print $1}')" || remote_sha=""

  # Branch no longer exists on the remote (typical: PR merged + auto-deleted,
  # rename, hand-pruned tip). Try to recover by switching to the remote's
  # default branch instead of dying with a cryptic `fatal: ambiguous
  # argument` later in the flow.
  if [ -z "$remote_sha" ]; then
    _bootstrap_recover_from_missing_upstream "$remote" "$branch" "$@"
    return 0
  fi

  # `--verify` so rev-parse on a missing ref outputs nothing and exits 128
  # (the bare form prints the ref name to stdout; 2>/dev/null swallows the
  # error message but the junk on stdout would pollute the SHA-equality
  # check below and force the slow fetch path on every run). The `|| true`
  # tail makes the assignment safe under `shopt -s inherit_errexit`
  # (bats-core enables this by default; nix/setup.sh does not, but better
  # to be defensive than rely on a flag that callers control).
  local_sha="$(git -C "$SCRIPT_ROOT" rev-parse --verify "$upstream" 2>/dev/null || true)"
  if [ -n "$local_sha" ] && [ "$remote_sha" = "$local_sha" ]; then
    [ "$(git -C "$SCRIPT_ROOT" rev-parse HEAD)" = "$local_sha" ] && return 0
    _bootstrap_refresh_apply "$upstream" "$@"
    return 0
  fi

  if ! git -C "$SCRIPT_ROOT" fetch --tags --prune --prune-tags --force "$remote" 2>/dev/null; then
    warn "failed to fetch from $remote, continuing with current revision"
    return 0
  fi
  local head_sha upstream_sha
  head_sha="$(git -C "$SCRIPT_ROOT" rev-parse HEAD)"
  upstream_sha="$(git -C "$SCRIPT_ROOT" rev-parse --verify "$upstream" 2>/dev/null || true)"
  if [ -z "$upstream_sha" ]; then
    # ls-remote saw the SHA but the post-fetch ref is missing - either a
    # race (concurrent force-push during fetch) or a refspec mismatch. Treat
    # as branch-deleted and let recovery handle it.
    _bootstrap_recover_from_missing_upstream "$remote" "$branch" "$@"
    return 0
  fi
  [ "$head_sha" = "$upstream_sha" ] && return 0
  _bootstrap_refresh_apply "$upstream" "$@"
}

# Apply upstream as new HEAD when the working tree is clean and HEAD is an
# ancestor of upstream (safe fast-forward). Bails with a warning when local
# work would be lost - protects feature-branch and dirty-tree development.
# On success, `exec`s the new setup.sh so the user invocation continues
# transparently with the refreshed source. NX_REEXECED is exported as a loop
# guard - the post-exec invocation skips the whole refresh phase via the
# guard at the top of phase_bootstrap_refresh_repo. exec failures fall
# through to set -e (script exits, EXIT trap records the failure).
_bootstrap_refresh_apply() {
  local upstream="$1"
  shift
  if [ -n "$(git -C "$SCRIPT_ROOT" status --porcelain 2>/dev/null)" ]; then
    warn "uncommitted changes in $SCRIPT_ROOT - skipping auto-update of repository"
    return 0
  fi
  if ! git -C "$SCRIPT_ROOT" merge-base --is-ancestor HEAD "$upstream" 2>/dev/null; then
    warn "local branch has diverged from $upstream - skipping auto-update"
    return 0
  fi
  if ! git -C "$SCRIPT_ROOT" reset --hard "$upstream" >/dev/null 2>&1; then
    warn "failed to reset to $upstream - skipping auto-update"
    return 0
  fi
  info "repository updated to $upstream - re-executing with new source"
  export NX_REEXECED=1
  exec bash "$SCRIPT_ROOT/nix/setup.sh" "$@"
}

# When the current branch's @{upstream} no longer exists on the remote
# (typical: PR merged + auto-deleted, branch renamed, hand-pruned tip),
# try to switch to the remote's default branch (main / master / etc.) so a
# stale clone doesn't get stuck. Refuses to switch when:
#   - the working tree has uncommitted changes (would be discarded by reset)
#   - HEAD has commits not on the default branch (would lose unmerged work)
#   - the remote default branch is itself unreachable (offline / misconfig)
# On success, exec's the new setup.sh against the now-default branch so the
# user invocation continues transparently in one go (parallel to
# _bootstrap_refresh_apply's exec).
_bootstrap_recover_from_missing_upstream() {
  local remote="$1" branch="$2"
  shift 2
  warn "current branch '$branch' no longer exists on $remote (likely merged/deleted upstream)"

  if [ -n "$(git -C "$SCRIPT_ROOT" status --porcelain 2>/dev/null)" ]; then
    warn "uncommitted changes in $SCRIPT_ROOT - skipping auto-recovery; commit/stash and re-run, or pass --skip-repo-update"
    return 0
  fi

  local default
  default="$(git -C "$SCRIPT_ROOT" symbolic-ref --short "refs/remotes/$remote/HEAD" 2>/dev/null | sed "s|^$remote/||")"
  if [ -z "$default" ]; then
    # symbolic-ref unset on older clones (pre-`git remote set-head`); probe
    # common default-branch names against the remote.
    local _cand
    for _cand in main master; do
      if [ -n "$(git -C "$SCRIPT_ROOT" ls-remote --heads "$remote" "$_cand" 2>/dev/null)" ]; then
        default="$_cand"
        break
      fi
    done
  fi
  if [ -z "$default" ]; then
    warn "could not determine default branch on $remote - skipping auto-recovery"
    return 0
  fi
  if [ "$branch" = "$default" ]; then
    # Default branch itself missing on the remote - more likely a transient
    # network quirk than a real deletion. Don't auto-switch (we have nowhere
    # to switch to); let the user investigate.
    warn "default branch '$default' itself appears missing on $remote - skipping auto-recovery"
    return 0
  fi

  # Pull the latest default-branch tip so the ancestry check sees current state.
  if ! git -C "$SCRIPT_ROOT" fetch --tags --prune --prune-tags --force "$remote" "$default" 2>/dev/null; then
    warn "failed to fetch $remote/$default - skipping auto-recovery"
    return 0
  fi

  if ! git -C "$SCRIPT_ROOT" merge-base --is-ancestor HEAD "refs/remotes/$remote/$default" 2>/dev/null; then
    warn "HEAD has commits not on $remote/$default - skipping auto-recovery; rebase/merge onto $default manually"
    return 0
  fi

  info "switching to '$default' (working tree clean, HEAD is ancestor of $remote/$default)"
  if ! git -C "$SCRIPT_ROOT" checkout -B "$default" "refs/remotes/$remote/$default" >/dev/null 2>&1; then
    warn "failed to checkout $default - skipping auto-recovery"
    return 0
  fi
  info "repository now on $default - re-executing with new source"
  export NX_REEXECED=1
  exec bash "$SCRIPT_ROOT/nix/setup.sh" "$@"
}

phase_bootstrap_check_root() {
  if [[ $EUID -eq 0 ]]; then
    err "Do not run the script as root (sudo)."
    exit 1
  fi
}

phase_bootstrap_resolve_paths() {
  SCRIPT_ROOT="${1:?phase_bootstrap_resolve_paths requires repo root}"
  NIX_ENV_VERSION="$(git -C "$SCRIPT_ROOT" describe --tags --dirty 2>/dev/null ||
    cat "$SCRIPT_ROOT/VERSION" 2>/dev/null ||
    git -C "$SCRIPT_ROOT" rev-parse --short HEAD 2>/dev/null ||
    echo "unknown")"
  export NIX_ENV_VERSION
  NIX_SRC="$SCRIPT_ROOT/nix"
  CONFIGURE_DIR="$SCRIPT_ROOT/nix/configure"
  ENV_DIR="$HOME/.config/nix-env"
  CONFIG_NIX="$ENV_DIR/config.nix"
}

# Provenance line printed early in setup so the user (and CI logs) can see
# which checkout + branch + version is actually running. Mirrors the same
# shape that nx_lifecycle.sh:_nx_lifecycle_setup prints when launching
# nix/setup.sh from the nx CLI; the version field is appended here so
# `Running setup from <path> (<branch> [<version>])` matches `nx version`.
# Always prints (no quiet_summary gate) - it's a one-line provenance marker
# useful even in quiet mode.
phase_bootstrap_print_banner() {
  local _branch
  _branch="$(git -C "$SCRIPT_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null)" || _branch=""
  printf '\n\e[96mRunning setup from %s' "$SCRIPT_ROOT"
  if [ -n "$_branch" ]; then
    printf ' (\e[3;90m%s\e[0;96m [\e[3;90m%s\e[0;96m])' "$_branch" "$NIX_ENV_VERSION"
  else
    printf ' ([\e[3;90m%s\e[0;96m])' "$NIX_ENV_VERSION"
  fi
  printf '\e[0m\n'
}

# Build ca-bundle.crt and self-heal stale cert env vars BEFORE any nix or
# git network call. Without this, a user who deletes ~/.config/certs/ca-bundle.crt
# (or whose previous run left a stale path in NIX_SSL_CERT_FILE / git
# http.sslCAInfo) hits opaque failures in nix profile commands during
# install_jq, because the inherited env var points at a missing file and
# nix's OpenSSL aborts before any of our error handlers print a message.
# build_ca_bundle is cheap (Linux: ln -sf to system bundle; macOS: Keychain
# dump via security) and works without nix being installed yet.
phase_bootstrap_ensure_certs() {
  # shellcheck source=../../../.assets/lib/certs.sh
  source "$SCRIPT_ROOT/.assets/lib/certs.sh"
  # Merge before build_ca_bundle so macOS rebuild picks up the local certs.
  merge_local_certs "$SCRIPT_ROOT/.assets/certs"
  build_ca_bundle
  # If env vars still point to a missing file (e.g. build_ca_bundle no-op'd
  # on an unsupported Linux distro without /etc/ssl/certs), unset so nix
  # tools fall back to their bundled cacert instead of aborting.
  if [ -n "${NIX_SSL_CERT_FILE:-}" ] && [ ! -f "$NIX_SSL_CERT_FILE" ]; then
    warn "NIX_SSL_CERT_FILE=$NIX_SSL_CERT_FILE points to missing file - unsetting for this run"
    unset NIX_SSL_CERT_FILE
  fi
  if [ -n "${SSL_CERT_FILE:-}" ] && [ ! -f "$SSL_CERT_FILE" ]; then
    warn "SSL_CERT_FILE=$SSL_CERT_FILE points to missing file - unsetting for this run"
    unset SSL_CERT_FILE
  fi
}

_source_nix_profile() {
  for nix_profile in \
    "$HOME/.nix-profile/etc/profile.d/nix.sh" \
    /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh; do
    if [ -f "$nix_profile" ]; then
      # shellcheck source=/dev/null
      . "$nix_profile"
      return 0
    fi
  done
  return 1
}

# Check whether a GID and UID range [base, base+32) are all unassigned on macOS.
_darwin_id_range_free() {
  local base=$1
  local end=$((base + 31))
  dscl . -list /Groups PrimaryGroupID 2>/dev/null |
    awk -v id="$base" '$NF == id {exit 1}' || return 1
  dscl . -list /Users UniqueID 2>/dev/null |
    awk -v lo="$base" -v hi="$end" '$NF >= lo && $NF <= hi {exit 1}' || return 1
  return 0
}

_install_nix_darwin() {
  info "Nix is not installed. Attempting automatic installation on macOS..."

  local id_base=""
  local candidate
  # prefer < 500 (macOS system band - hidden from login screen by default)
  # 300/400 are commonly reserved by macOS system services
  for candidate in 350 450 460 470 480 490 4000; do
    if _darwin_id_range_free "$candidate"; then
      id_base=$candidate
      break
    fi
    warn "GID/UID range $candidate is already in use, trying next..."
  done

  if [ -z "$id_base" ]; then
    _ir_error="Nix install failed: no free GID/UID range found"
    err "Could not find a free GID/UID range for Nix build users."
    err "Install Nix manually with a free range, e.g.:"
    err "  curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | \\"
    err "    sh -s -- install --nix-build-group-id <GID> --nix-build-user-id-base <UID_BASE>"
    exit 1
  fi

  local install_args=(install --no-confirm)
  if [ "$id_base" -ne 350 ]; then
    install_args+=(--nix-build-group-id "$id_base" --nix-build-user-id-base "$id_base")
    info "using custom GID $id_base and UID base $id_base"
  fi

  _io_install_nix "${install_args[@]}"

  _source_nix_profile
  if ! command -v nix &>/dev/null && [ -x "$HOME/.nix-profile/bin/nix" ]; then
    export PATH="$HOME/.nix-profile/bin:$PATH"
  fi

  if ! command -v nix &>/dev/null; then
    _ir_error="Nix installation completed but nix command not found"
    err "Nix installation completed but 'nix' command is not available."
    err "Open a new terminal and run setup.sh again."
    exit 1
  fi
  ok "Nix installed successfully"
}

phase_bootstrap_detect_nix() {
  if ! command -v nix &>/dev/null; then
    _source_nix_profile || true
  fi
  if ! command -v nix &>/dev/null && [ -x "$HOME/.nix-profile/bin/nix" ]; then
    export PATH="$HOME/.nix-profile/bin:$PATH"
  fi
  if ! command -v nix &>/dev/null; then
    if [ "$(uname -s)" = "Darwin" ]; then
      _install_nix_darwin
    else
      _ir_error="Nix is not installed"
      err "Nix is not installed. Install it first (requires root, one-time):"
      err "  curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install"
      exit 1
    fi
  fi
}

phase_bootstrap_verify_store() {
  if ! _io_nix store info &>/dev/null; then
    _ir_error="nix store is unreachable"
    err "nix store is unreachable. Possible causes:"
    err "  - nix daemon is not running (check: systemctl status nix-daemon)"
    err "  - nix was installed without --no-daemon and systemd is missing"
    err "Reinstall nix if needed: https://install.determinate.systems/nix"
    exit 1
  fi
}

phase_bootstrap_sync_env_dir() {
  mkdir -p "$ENV_DIR"
  cp "$NIX_SRC/flake.nix" "$ENV_DIR/"
  cp -r "$NIX_SRC/scopes" "$ENV_DIR/"
  # The validated nixpkgs revision. This is the only channel by which a new
  # rev reaches a machine - `nx upgrade` reads the synced copy and never
  # fetches it itself, so the rev advances when the repo is refreshed
  # (setup.sh auto-pulls, `nx self update` pulls then re-runs setup).
  #
  # Atomic, unlike the flake.nix/scopes.json copies above: those are read by
  # nix at build time, whereas this one is read by `nx upgrade` from an
  # interactive shell that can run *during* a setup. A torn read resolves to
  # no rev, which is safe (the ladder keeps the current lock rather than
  # reaching for HEAD) but silently skips the upgrade the user asked for.
  install_atomic "$NIX_SRC/nixpkgs_rev.json" "$ENV_DIR/nixpkgs_rev.json"
  # Sync scopes.json so nx commands can validate against the canonical
  # valid_scopes list at runtime (e.g. nx_scope.sh:add rejects overlay
  # names that collide with managed scopes). _nx_find_lib resolves it
  # via the same script_dir lookup as the .sh family files.
  cp "$SCRIPT_ROOT/.assets/lib/scopes.json" "$ENV_DIR/"
  # Atomic install for files that user shells may source/exec concurrently:
  # nx.sh is read on every `nx` invocation; nx_pkg/scope/profile/lifecycle.sh
  # are sourced by nx.sh at startup; profile_block.sh is sourced by
  # nx_profile.sh at runtime; nx_doctor.sh is exec'd by `nx doctor`. Plain
  # `cp` opens the dest with O_TRUNC and writes in chunks - a shell that
  # reads mid-write sees a half-written file (e.g. heredoc body without
  # its opening line, body lines then interpreted as commands).
  local _nx_lib
  # >>> nx-libs generated >>> (regenerate: python3 -m tests.hooks.gen_nx_completions)
  for _nx_lib in nx.sh nx_lifecycle.sh nx_pkg.sh nx_profile.sh nx_scope.sh nx_doctor.sh profile_block.sh cert_probe.sh nx_rev.sh nx_overlay.sh; do
    # <<< nx-libs generated <<<
    install_atomic "$SCRIPT_ROOT/.assets/lib/$_nx_lib" "$ENV_DIR/$_nx_lib"
  done
  chmod +x "$ENV_DIR/nx.sh"
  ok "synced nix declarations to $ENV_DIR"
}

phase_bootstrap_install_jq() {
  if ! command -v jq &>/dev/null; then
    info "first run - installing base packages via nix..."
    cat >"$CONFIG_NIX" <<BOOTSTRAP
{
  isInit = true;
  allowUnfree = false;
  scopes = [];
}
BOOTSTRAP
    # Without a lock, `nix profile add` resolves nixpkgs-unstable HEAD, which
    # no CI has built. --latest is not parsed yet; phase_nix_profile_update_flake
    # moves the lock to HEAD afterwards when it was passed.
    if [[ ! -f "$ENV_DIR/flake.lock" ]]; then
      # shellcheck source=../../../.assets/lib/nx_rev.sh
      source "$SCRIPT_ROOT/.assets/lib/nx_rev.sh"
      local _rev _rc=0
      _rev="$(_nx_rev_resolve "$ENV_DIR" false)"
      case "$_rev" in *" "*)
        _rev="${_rev#* }"
        _nix_profile_lock "flake lock" _io_nix flake lock \
          --override-input nixpkgs "github:nixos/nixpkgs/$_rev" "$ENV_DIR" || _rc=$?
        [[ $_rc -eq 0 ]] || _nix_profile_lock_failed "$_rc" "${_rev:0:12}"
        ;;
      esac
    fi
    if ! _io_nix profile add "path:$ENV_DIR" 2>&1; then
      warn "nix profile add failed (may already exist) - continuing with upgrade"
    fi
    _io_nix profile upgrade nix-env ||
      {
        _ir_error="nix bootstrap failed"
        err "$_ir_error"
        exit 1
      }
  fi
}

usage() {
  cat <<'EOF'
Usage: nix/setup.sh [options]

Additive: scope flags add to the existing config. Every run refreshes the
repo, moves nixpkgs to the CI-validated revision and upgrades packages to it.
`nx pin set <rev>` freezes the revision; --latest opts into nixpkgs HEAD.

Scope flags (add new packages - merged with existing config):
  --az          Azure CLI + azcopy
  --bun         Bun JavaScript/TypeScript runtime
  --conda       Miniforge (conda-forge)
  --docker      Docker post-install check (Docker itself installed separately)
  --gcloud      Google Cloud CLI
  --k8s-base    kubectl, kubelogin, helm, k9s, kubecolor, kubectx/kubens
  --k8s-dev     argo rollouts, cilium, flux, hubble, kustomize, trivy
  --k8s-ext     minikube, k3d, kind
  --nodejs      Node.js
  --playwright  Playwright CLI (uv) + Chromium (nix on Linux)
  --pwsh        PowerShell
  --python      uv + prek (python managed by uv/conda, not nix)
  --rice        btop, cmatrix, cowsay, fastfetch
  --shell       fzf, eza, bat, ripgrep, yq
  --terraform   terraform, tflint
  --zsh         zsh plugins (autosuggestions, syntax-highlighting, completions)
  --all         Enable all scopes above

Options:
  --remove <scope> [...]    Remove one or more scopes (space-separated)
  --latest                  Use nixpkgs-unstable HEAD instead of the validated revision
  --allow-unfree            Allow unfree (proprietary-licensed) nix packages
  --omp-theme <name>        Install oh-my-posh with theme (base, nerd, powerline, ...)
  --starship-theme <name>   Install starship with theme (base, nerd, or a starship preset)
  --overlay <address>       Subscribe to an overlay by name (repeatable): '<repo>#<overlay>',
                            e.g. 'github:<owner>/<repo>#k8s', 'github:<owner>/<repo>/v2#k8s',
                            '/opt/overlays#k8s' (a local folder, copied as it is)
  --unattended              Skip all interactive steps (gh auth, SSH key registration, git config)
  --skip-repo-update        Skip the git fetch + fast-forward of the source repo
  --update-modules          Update installed PowerShell modules
  -h, --help                Show this help
EOF
}

# Every option nix/setup.sh accepts. phase_bootstrap_parse_args does the real
# parsing but needs scope_add from scopes.sh, which needs jq - installed nine
# steps in - so it cannot be the thing that rejects a typo. This list exists to
# recognise flags with no dependencies at all. The two must stay in sync;
# test_setup_args.bats asserts set equality against the case statement below.
NX_SETUP_FLAGS=(
  -h --help
  --az --bun --conda --docker --gcloud --k8s-base --k8s-dev --k8s-ext
  --nodejs --playwright --pwsh --python --rice --shell --terraform --zsh
  --all --omp-theme --starship-theme --remove
  --unattended --register-ssh-key --skip-repo-update --update-modules
  --allow-unfree --upgrade --latest --quiet-summary --sync-only --skip-configure --overlay
)

# Map a rejected token onto the flag the user probably meant. Covers the two
# forms people actually type: a dropped leading dash (`-omp-theme`) and the
# underscore spelling, which is what .assets/scripts/linux_setup.sh takes.
_nx_suggest_flag() {
  local bare="$1" norm f
  while [ "${bare#-}" != "$bare" ]; do bare="${bare#-}"; done
  norm="--${bare//_/-}"
  for f in "${NX_SETUP_FLAGS[@]}"; do
    if [ "$norm" = "$f" ]; then
      printf '%s' "$f"
      return 0
    fi
  done
  return 0
}

# Reject unknown options before anything is fetched, written or installed.
# Runs first in nix/setup.sh, ahead of the repo refresh, so a mistyped flag
# costs nothing instead of surfacing after a git pull and a nix profile
# install. Only tokens starting with `-` are checked; flag values never do.
phase_bootstrap_validate_args() {
  local arg f known suggestion
  for arg in "$@"; do
    case "$arg" in
    -*) ;;
    *) continue ;;
    esac
    known=false
    for f in "${NX_SETUP_FLAGS[@]}"; do
      if [ "$arg" = "$f" ]; then
        known=true
        break
      fi
    done
    [ "$known" = true ] && continue
    err "Unknown option: $arg"
    suggestion="$(_nx_suggest_flag "$arg")"
    [ -n "$suggestion" ] && printf 'Did you mean %s?\n' "$suggestion" >&2
    printf 'Run nix/setup.sh --help for the full list of options.\n' >&2
    exit 2
  done
}

phase_bootstrap_parse_args() {
  omp_theme=""
  starship_theme=""
  unattended="false"
  update_modules="false"
  quiet_summary="false"
  upgrade_latest="false"
  allow_unfree="false"
  remove_scopes=()
  _scope_set=" "
  any_scope=false
  overlay_args=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
    -h | --help)
      _ir_skip=true
      usage
      exit 0
      ;;
    --az | --bun | --conda | --docker | --gcloud | --k8s-base | --k8s-dev | --k8s-ext | \
      --nodejs | --playwright | --pwsh | --python | --rice | --shell | --terraform | --zsh)
      scope_add "${1#--}"
      any_scope=true
      ;;
    --all)
      for s in "${VALID_SCOPES[@]}"; do
        [[ "$s" == "oh_my_posh" || "$s" == "starship" ]] && continue
        scope_add "$s"
      done
      any_scope=true
      ;;
    --omp-theme)
      omp_theme="${2:-}"
      scope_add oh_my_posh
      any_scope=true
      shift
      ;;
    --starship-theme)
      starship_theme="${2:-}"
      scope_add starship
      any_scope=true
      shift
      ;;
    --overlay)
      if [[ -z "${2:-}" || "$2" == --* ]]; then
        err "--overlay requires an address, e.g. github:<owner>/<repo>#<overlay>"
        exit 2
      fi
      # a relative folder resolves against where setup started
      case "$2" in
      github:* | *://* | *@*:* | /*) overlay_args+=("$2") ;;
      *) overlay_args+=("${NX_CALLER_PWD:-$PWD}/$2") ;;
      esac
      shift
      ;;
    --remove)
      shift
      while [[ $# -gt 0 && "$1" != --* ]]; do
        remove_scopes+=("${1//-/_}")
        shift
      done
      if [[ ${#remove_scopes[@]} -eq 0 ]]; then
        err "--remove requires at least one scope name"
        usage
        exit 2
      fi
      continue
      ;;
    --unattended)
      unattended="true"
      ;;
    --register-ssh-key)
      # CLEANUP: CQ-005
      warn "--register-ssh-key is the default now and can be dropped"
      ;;
    --skip-repo-update | --sync-only | --skip-configure)
      # consumed earlier (phase_bootstrap_refresh_repo, nix/setup.sh); accept
      # here so parse_args doesn't reject them as unknown options
      ;;
    --update-modules)
      update_modules="true"
      ;;
    --allow-unfree)
      allow_unfree="true"
      ;;
    --upgrade)
      # CLEANUP: CQ-004
      warn "--upgrade is the default now and can be dropped"
      ;;
    --latest)
      upgrade_latest="true"
      ;;
    --quiet-summary)
      quiet_summary="true"
      ;;
    *)
      err "Unknown option: $1"
      usage
      exit 2
      ;;
    esac
    shift
  done

  # normalize hyphenated flag names to underscored scope names
  _scope_set="${_scope_set//-/_}"
  # what the flags asked for, before config.nix and overlays add to the set
  _cli_scope_set="$_scope_set"
}
