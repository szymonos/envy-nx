# phase: summary
# Mode detection and final status output.
# shellcheck disable=SC2154  # remove_scopes, any_scope,
#   quiet_summary, platform, _scope_sorted - set by bootstrap/platform phases
#
# Reads:  remove_scopes, any_scope, quiet_summary,
#         platform, _scope_sorted, NX_REV_WARNING, upgrade_latest
# Writes: _mode

phase_summary_detect_mode() {
  if [[ ${#remove_scopes[@]} -gt 0 ]]; then
    _mode="remove"
  elif [[ "$any_scope" == "true" ]]; then
    _mode="install"
  else
    _mode="upgrade"
  fi
}

# Printed even with --quiet-summary: the caller's own summary cannot know the
# nixpkgs lock failed.
_summary_rev_warning() {
  [[ -n "${NX_REV_WARNING:-}" ]] || return 0
  local _retry="nx upgrade"
  [[ "${upgrade_latest:-false}" == "true" ]] && _retry="nx upgrade --latest"
  printf "\e[93;1m%s\e[0m\n" "$NX_REV_WARNING"
  printf "\e[93mThe download or lock failed, so the old revision was kept. Run \e[4m%s\e[24m to retry.\e[0m\n" "$_retry"
}

phase_summary_print() {
  if [[ "$quiet_summary" == "true" ]]; then
    _summary_rev_warning
    return 0
  fi

  printf "\n\e[95;1m<< Setup completed successfully >>\e[0m\n"
  if [[ "$_mode" == "remove" ]]; then
    printf "\e[90mPlatform: %s | Mode: remove | Removed: %s | Scopes: %s\e[0m\n" "$platform" "${remove_scopes[*]}" "${_scope_sorted[*]}"
  else
    printf "\e[90mPlatform: %s | Mode: %s | Scopes: %s\e[0m\n" "$platform" "$_mode" "${_scope_sorted[*]}"
  fi
  _summary_rev_warning
  local invoking_shell
  invoking_shell="$(ps -o comm= -p "$PPID" 2>/dev/null | sed 's/^-//')" || true
  invoking_shell="${invoking_shell:-$(basename "$SHELL")}"
  case "$invoking_shell" in
  zsh) printf "\e[97mRestart your terminal or run \e[4msource ~/.zshrc\e[24m to apply changes.\e[0m\n\n" ;;
  bash) printf "\e[97mRestart your terminal or run \e[4msource ~/.bashrc\e[24m to apply changes.\e[0m\n\n" ;;
  pwsh) printf "\e[97mRestart your terminal or run \e[4m. \$PROFILE\e[24m to apply changes.\e[0m\n\n" ;;
  *) printf "\e[97mRestart your terminal to apply changes.\e[0m\n\n" ;;
  esac
}
