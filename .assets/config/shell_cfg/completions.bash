# bash tab completions for the nx command
# Generated from .assets/lib/nx_surface.json - DO NOT EDIT
# Regenerate with: python3 -m tests.hooks.gen_nx_completions

function _nx_completions() {
  local cur prev
  cur="${COMP_WORDS[COMP_CWORD]}"
  prev="${COMP_WORDS[COMP_CWORD - 1]}"

  if [ "$COMP_CWORD" -eq 1 ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "search install add remove uninstall upgrade update rollback list ls scope overlay pin profile setup prompt self doctor prune gc clean version help" -- "$cur")
  elif [ "$COMP_CWORD" -eq 2 ] && [ "$prev" = "scope" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "list show tree add edit remove rm" -- "$cur")
  elif [ "$COMP_CWORD" -eq 2 ] && [ "$prev" = "overlay" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "add remove rm update browse" -- "$cur")
  elif [ "$COMP_CWORD" -eq 2 ] && [ "$prev" = "pin" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "set remove rm show help" -- "$cur")
  elif [ "$COMP_CWORD" -eq 2 ] && [ "$prev" = "profile" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "doctor regenerate uninstall help" -- "$cur")
  elif [ "$COMP_CWORD" -eq 2 ] && [ "$prev" = "prompt" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "omp starship list help" -- "$cur")
  elif [ "$COMP_CWORD" -eq 2 ] && [ "$prev" = "self" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "update path help" -- "$cur")
  elif [ "$COMP_CWORD" -ge 2 ] && [ "${COMP_WORDS[1]}" = "upgrade" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--latest" -- "$cur")
  elif [ "$COMP_CWORD" -ge 2 ] && [ "${COMP_WORDS[1]}" = "update" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--latest" -- "$cur")
  elif [ "$COMP_CWORD" -ge 2 ] && [ "${COMP_WORDS[1]}" = "setup" ]; then
    case "$prev" in
    --omp-theme)
      while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "base nerd nerdplain powerline" -- "$cur")
      ;;
    --starship-theme)
      while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "base nerd omp_base omp_nerd" -- "$cur")
      ;;
    --remove)
      local _scopes _env="$HOME/.config/nix-env" _nl=$'\n'
      _scopes="$(sed -n '/scopes[[:space:]]*=[[:space:]]*\[/,/\]/{ s/^[[:space:]]*"\([^"]*\)".*/\1/p; }' "$_env/config.nix" 2>/dev/null | sed 's/^local_//')"
      local _f _n
      for _f in "$_env/scopes"/local_*.nix; do
        [ -f "$_f" ] || continue
        _n="$(basename "$_f" .nix)"
        _n="${_n#local_}"
        echo "$_scopes" | grep -qx "$_n" 2>/dev/null || _scopes="${_scopes:+$_scopes$_nl}$_n"
      done
      [ -n "$_scopes" ] && while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "$_scopes" -- "$cur")
      ;;
    *)
      while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--az --bun --conda --docker --gcloud --k8s-base --k8s-dev --k8s-ext --nodejs --playwright --pwsh --python --rice --shell --terraform --zsh --all --latest --allow-unfree --unattended --skip-repo-update --update-modules --omp-theme --starship-theme --remove --overlay --help -h" -- "$cur")
      ;;
    esac
  elif [ "$COMP_CWORD" -ge 2 ] && [ "${COMP_WORDS[1]}" = "doctor" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--strict --json" -- "$cur")
  elif [ "$COMP_CWORD" -ge 3 ] && [ "${COMP_WORDS[1]}" = "overlay" ] && [ "${COMP_WORDS[2]}" = "add" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--ref --as --all" -- "$cur")
  elif [ "$COMP_CWORD" -ge 3 ] && [ "${COMP_WORDS[1]}" = "overlay" ] && [ "${COMP_WORDS[2]}" = "browse" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--ref" -- "$cur")
  elif [ "$COMP_CWORD" -ge 3 ] && [ "${COMP_WORDS[1]}" = "profile" ] && [ "${COMP_WORDS[2]}" = "regenerate" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--dry-run --shell" -- "$cur")
  elif [ "$COMP_CWORD" -ge 3 ] && [ "${COMP_WORDS[1]}" = "self" ] && [ "${COMP_WORDS[2]}" = "update" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--force" -- "$cur")
  elif [ "$COMP_CWORD" -ge 3 ] && [ "${COMP_WORDS[1]}" = "scope" ] && { [ "${COMP_WORDS[2]}" = "show" ] || [ "${COMP_WORDS[2]}" = "edit" ] || [ "${COMP_WORDS[2]}" = "remove" ] || [ "${COMP_WORDS[2]}" = "rm" ]; }; then
    local _scopes _env="$HOME/.config/nix-env" _nl=$'\n'
    _scopes="$(sed -n '/scopes[[:space:]]*=[[:space:]]*\[/,/\]/{ s/^[[:space:]]*"\([^"]*\)".*/\1/p; }' "$_env/config.nix" 2>/dev/null | sed 's/^local_//')"
    local _f _n
    for _f in "$_env/scopes"/local_*.nix; do
      [ -f "$_f" ] || continue
      _n="$(basename "$_f" .nix)"
      _n="${_n#local_}"
      echo "$_scopes" | grep -qx "$_n" 2>/dev/null || _scopes="${_scopes:+$_scopes$_nl}$_n"
    done
    [ -n "$_scopes" ] && while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "$_scopes" -- "$cur")
  elif [ "$COMP_CWORD" -ge 3 ] && [ "${COMP_WORDS[1]}" = "prompt" ] && { [ "${COMP_WORDS[2]}" = "omp" ]; }; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "base nerd nerdplain powerline" -- "$cur")
  elif [ "$COMP_CWORD" -ge 3 ] && [ "${COMP_WORDS[1]}" = "prompt" ] && { [ "${COMP_WORDS[2]}" = "starship" ]; }; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "base nerd omp_base omp_nerd" -- "$cur")
  elif [ "$COMP_CWORD" -ge 2 ] && { [ "${COMP_WORDS[1]}" = "remove" ] || [ "${COMP_WORDS[1]}" = "uninstall" ]; }; then
    local _pkgs
    _pkgs="$(sed -n 's/^[[:space:]]*"\([^"]*\)".*/\1/p' "$HOME/.config/nix-env/packages.nix" 2>/dev/null)"
    [ -n "$_pkgs" ] && while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "$_pkgs" -- "$cur")
  fi
  if [ "$COMP_CWORD" -ge 2 ] && [[ "$cur" == -* ]] && [ "${COMP_WORDS[1]}" != "setup" ]; then
    while IFS= read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "--help -h" -- "$cur")
  fi
}
if [[ $- == *i* ]]; then
  complete -F _nx_completions nx
fi
