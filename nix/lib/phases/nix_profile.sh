# phase: nix-profile
# Flake update, nix profile upgrade, MITM proxy certificate detection.
# shellcheck disable=SC2154  # ENV_DIR, upgrade_latest, SCRIPT_ROOT - set by bootstrap phase
#
# Reads:  ENV_DIR, DEV_ENV_DIR, upgrade_latest, SCRIPT_ROOT, NIX_ENV_TLS_PROBE_URL
# Writes: NX_REV_MODE, NX_REV_SHA, NX_LOCK_BACKUP, NX_REV_WARNING, _ir_error,
#         NIX_SSL_CERT_FILE, SSL_CERT_FILE

# Resolve which nixpkgs revision this run should lock, using the same ladder as
# `nx upgrade` (.assets/lib/nx_rev.sh). Both entry points must agree - if they
# don't, which nixpkgs a user ends up on depends on whether they typed
# `nx upgrade` or re-ran setup.sh.
phase_nix_profile_load_rev() {
  # shellcheck source=../../../.assets/lib/nx_rev.sh
  source "$SCRIPT_ROOT/.assets/lib/nx_rev.sh"
  local _resolved
  _resolved="$(_nx_rev_resolve "$ENV_DIR" "${upgrade_latest:-false}")"
  NX_REV_MODE="${_resolved%% *}"
  NX_REV_SHA=""
  case "$_resolved" in *" "*) NX_REV_SHA="${_resolved#* }" ;; esac
}

phase_nix_profile_print_mode() {
  if [[ ! -f "$ENV_DIR/flake.lock" ]]; then
    info "first run - resolving nixpkgs and installing..."
  else
    case "$NX_REV_MODE" in
    pinned) info "pinning nixpkgs to $NX_REV_SHA..." ;;
    validated) info "upgrading to the validated nixpkgs ${NX_REV_SHA:0:12}..." ;;
    latest) info "upgrading to nixpkgs-unstable HEAD - not validated by CI..." ;;
    *) info "no validated revision on disk - keeping the current lock..." ;;
    esac
  fi
}

phase_nix_profile_update_flake() {
  NX_LOCK_BACKUP=""
  NX_REV_WARNING=""
  if [[ -f "$ENV_DIR/flake.lock" ]]; then
    # Refuse to move backwards on an existing install. Mirrors the same guard
    # in _nx_pkg_upgrade: a user who moved ahead with --latest must not be
    # dragged back whenever the CI bump is lagging behind them.
    if [[ "$NX_REV_MODE" == "validated" ]]; then
      local _cand_epoch
      _cand_epoch="$(_nx_rev_json_field "$ENV_DIR/nixpkgs_rev.json" lastModified)"
      if _nx_rev_is_downgrade "$ENV_DIR" "$_cand_epoch"; then
        info "already at or ahead of the validated revision - keeping the current lock"
        return 0
      fi
    fi
    # Restored by the EXIT trap in nix/setup.sh unless phase_nix_profile_apply
    # gets the new revision into the profile.
    NX_LOCK_BACKUP="$(_nx_lock_backup "$ENV_DIR")" || {
      _ir_error="could not back up flake.lock"
      err "$_ir_error - aborting to protect the current revision"
      exit 1
    }
  elif [[ -z "$NX_REV_SHA" ]]; then
    # A first install with a revision still locks it up front: left to itself
    # `nix profile add` resolves nixpkgs-unstable HEAD, which no CI has built.
    return 0
  fi
  local _rc=0 _target=""
  case "$NX_REV_MODE" in
  pinned | validated)
    _target="${NX_REV_SHA:0:12}"
    _nix_profile_lock "flake lock" _io_nix flake lock \
      --override-input nixpkgs "github:nixos/nixpkgs/$NX_REV_SHA" "$ENV_DIR" || _rc=$?
    ;;
  latest)
    _target="nixpkgs-unstable HEAD"
    _nix_profile_lock "flake update" _io_nix flake update --flake "$ENV_DIR" || _rc=$?
    ;;
  *)
    warn "no validated nixpkgs revision found - keeping the current lock"
    ;;
  esac
  [[ $_rc -eq 0 ]] || _nix_profile_lock_failed "$_rc" "$_target"
}

# $1 exit code of _nix_profile_lock, $2 the target that was not applied.
# An existing install keeps its lock and warns. A first install stops: falling
# back would install nixpkgs-unstable HEAD, which the never-downgrade guard then
# keeps, so no retry could reach the validated revision.
_nix_profile_lock_failed() {
  # The EXIT trap in nix/setup.sh restores the lock backup.
  [[ $1 -eq 130 ]] && exit 130
  if [[ ! -f "$ENV_DIR/flake.lock" ]]; then
    _ir_error="could not lock nixpkgs $2"
    err "$_ir_error - re-run setup to retry the download"
    exit 1
  fi
  NX_REV_WARNING="$(_nx_rev_not_applied_msg "$ENV_DIR" "$2")"
  warn "$NX_REV_WARNING - using existing lock"
}

# Run a nixpkgs lock command, retrying once: nix never resumes a partial
# download, so a transfer cut short fails the whole lock and the next attempt
# starts from zero.
# nix draws its progress bar only when stderr is a terminal (--log-format bar
# does not override that), so the first attempt streams straight through. The
# retry is teed: its error decides the outcome and is copied into setup.log.
# nix exits 1 on Ctrl-C, so the trap is what keeps an interrupt from starting
# the retry; it returns 130 then.
# $1 label for messages, $2.. the command.
_nix_profile_lock() {
  local _label="$1" _int=false _rc=0 _err
  shift
  trap '_int=true' INT TERM
  "$@" || _rc=$?
  if [[ $_rc -ne 0 && "$_int" == "false" ]]; then
    warn "$_label failed - retrying once..."
    _err="$(mktemp)"
    _rc=0
    (
      set -o pipefail
      "$@" 2>&1 1>&3 | tee "$_err" >&2
    ) 3>&1 || _rc=$?
    if [[ $_rc -ne 0 && "$_int" == "false" && -n "${_SETUP_LOG_FILE:-}" ]]; then
      # progress redraws end in \r, not \n
      printf '%s|WARNING|%s|<%s>%s: %s failed: %s\n' "$(date +'%Y-%m-%d %H:%M:%S')" \
        "${BASH_SOURCE[0]##*/}:$LINENO" "${_ir_phase:-main}" "${FUNCNAME[0]}" "$_label" \
        "$(tr '\r' '\n' <"$_err" | sed '/^[[:space:]]*$/d' | tail -n 5 | tr -s ' \n' ' ')" \
        >>"$_SETUP_LOG_FILE"
    fi
    rm -f "$_err"
  fi
  trap - INT TERM
  [[ "$_int" == "true" ]] && return 130
  return $_rc
}

phase_nix_profile_apply() {
  SECONDS=0
  # narHash is the flake's content hash (stable across mtime bumps). Stored
  # OUTSIDE ENV_DIR (~/.config/dev-env/, alongside install.json) so writing
  # it doesn't itself advance the path:flake's lastModified.
  local _narhash _last_narhash _cookie="$DEV_ENV_DIR/last-applied-narhash"
  _narhash="$(_io_nix flake metadata "$ENV_DIR" --json 2>/dev/null | jq -r '.locked.narHash // empty' 2>/dev/null)" || _narhash=""
  _last_narhash="$(cat "$_cookie" 2>/dev/null || true)"

  if ! _io_nix profile list --json 2>/dev/null | grep -q 'nix-env'; then
    _io_nix profile add "path:$ENV_DIR" 2>&1 ||
      {
        _ir_error="nix profile add failed"
        err "$_ir_error"
        exit 1
      }
  fi

  # Skip the upgrade only when we have positive evidence it would be a
  # no-op: narHash covers flake.lock, config.nix and packages.nix, and the
  # cookie is written only after a successful upgrade. If narHash is
  # unavailable (jq missing, flake metadata failed) the upgrade runs anyway.
  if [[ -n "$_narhash" && "$_narhash" = "$_last_narhash" ]]; then
    ok "nix profile already in sync (narHash unchanged) - skipped upgrade"
  else
    _io_nix profile upgrade nix-env ||
      {
        _ir_error="nix profile upgrade failed"
        err "$_ir_error"
        exit 1
      }
  fi
  [[ -n "${NX_LOCK_BACKUP:-}" ]] && rm -f "$NX_LOCK_BACKUP"
  NX_LOCK_BACKUP=""

  if [[ -n "$_narhash" ]]; then
    mkdir -p "$DEV_ENV_DIR"
    printf '%s\n' "$_narhash" >"$_cookie"
  fi
  ok "nix profile updated in ${SECONDS}s"
}

phase_nix_profile_mitm_probe() {
  # shellcheck source=../../../.assets/lib/certs.sh
  source "$SCRIPT_ROOT/.assets/lib/certs.sh"

  # ca-bundle.crt is also built early in phase_bootstrap_ensure_certs so
  # it exists before any nix/git network call inherits NIX_SSL_CERT_FILE
  # from the user's managed env block. Calling it again here is idempotent
  # (Linux: ln -sf overwrite; macOS: Keychain dump via mktemp+mv) and
  # keeps phase_nix_profile_mitm_probe self-contained for unit testing.
  local ca_bundle="$HOME/.config/certs/ca-bundle.crt"
  local custom_certs="$HOME/.config/certs/ca-custom.crt"
  build_ca_bundle

  # Probe-first on all platforms: intercept certs only when nix tools
  # can't verify TLS on their own (MITM proxy / corporate CA). Gate on
  # ca-custom.crt (the cause), not ca-bundle.crt (the derivative).
  if [[ ! -f "$custom_certs" ]]; then
    # The only portable MITM signal is `openssl s_client -CAfile
    # <Mozilla-only bundle>`: -CAfile overrides system trust store and
    # inherited SSL_CERT_FILE / NIX_SSL_CERT_FILE on every platform.
    # Nix's cacert package ships a Mozilla-only bundle at a known path -
    # use it. (curl --cacert was previously tried but is silently ignored
    # by macOS system curl when built against Secure Transport, and is
    # additive-with-SSL_CERT_FILE on Debian's curl/OpenSSL.)
    #
    # `cacert` and `openssl` are both in base.nix (always installed), so
    # if nix is set up at all the openssl-pinned branch is what runs. The
    # `_io_curl_probe` fallback only fires when nix isn't available - on
    # Linux it trusts /etc/ssl/certs/ and will silently miss MITM, but
    # that's the best we can do without a known-good Mozilla bundle.
    local _probe_failed=false _mozilla_bundle="" _candidate
    for _candidate in \
      "$HOME/.nix-profile/etc/ssl/certs/ca-bundle.crt" \
      "$HOME/.nix-profile/etc/ssl/certs/ca-certificates.crt"; do
      if [[ -f "$_candidate" ]]; then
        _mozilla_bundle="$_candidate"
        break
      fi
    done
    if [[ -n "$_mozilla_bundle" ]] && command -v openssl >/dev/null 2>&1; then
      _io_curl_probe_pinned "$NIX_ENV_TLS_PROBE_URL" "$_mozilla_bundle" || _probe_failed=true
    else
      _io_curl_probe "$NIX_ENV_TLS_PROBE_URL" || _probe_failed=true
    fi
    if [[ "$_probe_failed" == "true" ]] && command -v openssl &>/dev/null; then
      # Distinguish cert failure (MITM/corporate CA) from network failure
      # (DNS down, captive portal, transient outage). The bypass probe
      # disables verification entirely (-k), so no cacert is needed -
      # any working curl will do.
      local _bypass_ok=false
      _io_curl_probe_insecure "$NIX_ENV_TLS_PROBE_URL" && _bypass_ok=true
      if [[ "$_bypass_ok" == "true" ]]; then
        info "corporate TLS proxy detected on $NIX_ENV_TLS_PROBE_URL - importing its certificates into ~/.config/certs/ca-custom.crt so nix-built tools can connect (this is expected on corporate networks)"
        # cert_intercept rebuilds ca-bundle.crt itself when it adds certs
        cert_intercept
      else
        warn "TLS probe to $NIX_ENV_TLS_PROBE_URL failed for non-cert reason (DNS/network/captive portal) - skipping cert interception"
      fi
    fi
  fi

  # Configure env vars and git for all nix-built tools
  if [[ -f "$ca_bundle" ]]; then
    export NIX_SSL_CERT_FILE="$ca_bundle"
    export SSL_CERT_FILE="$ca_bundle"
    _io_run git config --global http.sslCAInfo "$ca_bundle"
    ok "configured CA bundle for nix tools ($ca_bundle)"
  fi
}
