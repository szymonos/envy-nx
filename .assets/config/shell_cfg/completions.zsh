# zsh tab completions for the nx command
# Generated from .assets/lib/nx_surface.json - DO NOT EDIT
# Regenerate with: python3 -m tests.hooks.gen_nx_completions

function _nx() {
  local -a subcmds
  subcmds=(
    'search:search nixpkgs for a package'
    'install:install packages from nixpkgs'
    'add:install packages from nixpkgs'
    'remove:remove installed packages'
    'uninstall:remove installed packages'
    'upgrade:update nx, upgrade packages to the validated nixpkgs revision, refresh shell profiles'
    'update:update nx, upgrade packages to the validated nixpkgs revision, refresh shell profiles'
    'rollback:rollback to previous profile generation'
    'list:list installed packages'
    'ls:list installed packages'
    'scope:manage scopes'
    'overlay:manage overlay subscriptions'
    'pin:manage nixpkgs revision pin'
    'profile:manage shell profile blocks'
    'setup:add or remove scopes and themes, then upgrade (runs nix/setup.sh)'
    'prompt:switch the oh-my-posh or starship theme without running setup'
    'self:manage the source repository'
    'doctor:run health checks'
    'prune:remove old profile generations'
    'gc:run nix garbage collection'
    'clean:run nix garbage collection'
    'version:show version information'
    'help:show help'
  )

  if (( CURRENT == 2 )); then
    _describe 'nx command' subcmds
    return
  fi

  case "${words[2]}" in
  remove|uninstall)
    local -a _pkgs
    _pkgs=("${(@f)$(sed -n 's/^[[:space:]]*"\([^"]*\)".*/\1/p' "$HOME/.config/nix-env/packages.nix" 2>/dev/null)}")
    [[ -n "${_pkgs[*]}" ]] && _describe 'package' _pkgs
    ;;
  upgrade|update)
    local -a upgrade_flags
    upgrade_flags=(
      '--latest:use nixpkgs-unstable HEAD instead of the validated revision (unvalidated)'
    )
    _describe 'upgrade flag' upgrade_flags
    ;;
  scope)
    if (( CURRENT == 3 )); then
      local -a scope_cmds
      scope_cmds=(
        'list:list all scopes'
        'show:show scope contents'
        'tree:show scope dependency tree'
        'add:create a new overlay scope'
        'edit:edit a scope file'
        'remove:remove an overlay scope'
        'rm:remove an overlay scope'
      )
      _describe 'scope command' scope_cmds
    elif (( CURRENT >= 4 )); then
      case "${words[3]}" in
      show|edit|remove|rm)
        local _env="$HOME/.config/nix-env"
        local -a _scopes
        _scopes=("${(@f)$(sed -n '/scopes[[:space:]]*=[[:space:]]*\[/,/\]/{
          s/^[[:space:]]*"\([^"]*\)".*/\1/p
        }' "$_env/config.nix" 2>/dev/null | sed 's/^local_//')}")
        local _f _n
        for _f in "$_env/scopes"/local_*.nix(N); do
          _n="${${_f:t:r}#local_}"
          if ! (( ${_scopes[(Ie)$_n]} )); then
            _scopes+=("$_n")
          fi
        done
        _describe 'scope name' _scopes
        ;;
      esac
    fi
    ;;
  overlay)
    if (( CURRENT == 3 )); then
      local -a overlay_cmds
      overlay_cmds=(
        'add:subscribe to overlays by name and apply them'
        'remove:drop subscriptions and their scopes'
        'rm:drop subscriptions and their scopes'
        'update:fetch every subscription and apply the changes'
        'browse:list the overlays in a repository'
      )
      _describe 'overlay command' overlay_cmds
    elif (( CURRENT >= 4 )); then
      if [[ "${words[3]}" == "add" ]]; then
        local -a add_flags
        add_flags=(
          '--ref:tag or branch to follow'
          '--as:subscription name for one overlay'
          '--all:every overlay in the repository'
        )
        _describe 'flag' add_flags
      fi
      if [[ "${words[3]}" == "browse" ]]; then
        local -a browse_flags
        browse_flags=(
          '--ref:tag or branch to read'
        )
        _describe 'flag' browse_flags
      fi
    fi
    ;;
  pin)
    if (( CURRENT == 3 )); then
      local -a pin_cmds
      pin_cmds=(
        'set:pin nixpkgs to a specific revision'
        'remove:remove the nixpkgs pin'
        'rm:remove the nixpkgs pin'
        'show:show current pin'
        'help:show pin help'
      )
      _describe 'pin command' pin_cmds
    fi
    ;;
  profile)
    if (( CURRENT == 3 )); then
      local -a profile_cmds
      profile_cmds=(
        'doctor:check profile block health'
        'regenerate:regenerate profile blocks'
        'uninstall:remove profile blocks'
        'help:show profile help'
      )
      _describe 'profile command' profile_cmds
    elif (( CURRENT >= 4 )); then
      if [[ "${words[3]}" == "regenerate" ]]; then
        local -a regenerate_flags
        regenerate_flags=(
          '--dry-run:render blocks to stdout without modifying rc files'
          '--shell:target shell for --dry-run (bash|zsh)'
        )
        _describe 'flag' regenerate_flags
      fi
    fi
    ;;
  setup)
    case "${words[CURRENT-1]}" in
    --omp-theme)
      _values 'theme' base nerd nerdplain powerline
      ;;
    --starship-theme)
      _values 'theme' base nerd omp_base omp_nerd
      ;;
    --remove)
      local _env="$HOME/.config/nix-env"
      local -a _scopes
      _scopes=("${(@f)$(sed -n '/scopes[[:space:]]*=[[:space:]]*\[/,/\]/{
        s/^[[:space:]]*"\([^"]*\)".*/\1/p
      }' "$_env/config.nix" 2>/dev/null | sed 's/^local_//')}")
      local _f _n
      for _f in "$_env/scopes"/local_*.nix(N); do
        _n="${${_f:t:r}#local_}"
        if ! (( ${_scopes[(Ie)$_n]} )); then
          _scopes+=("$_n")
        fi
      done
      _describe 'scope name' _scopes
      ;;
    *)
      local -a setup_flags
      setup_flags=(
        '--az:Azure CLI + azcopy'
        '--bun:Bun JavaScript/TypeScript runtime'
        '--conda:Miniforge'
        '--docker:Docker post-install check'
        '--gcloud:Google Cloud CLI'
        '--k8s-base:kubectl, kubelogin, helm, k9s, kubecolor'
        '--k8s-dev:argo, cilium, flux, hubble, kustomize, trivy'
        '--k8s-ext:minikube, k3d, kind'
        '--nodejs:Node.js'
        '--playwright:Playwright CLI + Chromium'
        '--pwsh:PowerShell'
        '--python:uv + prek'
        '--rice:btop, cmatrix, cowsay, fastfetch'
        '--shell:fzf, eza, bat, ripgrep, yq'
        '--terraform:terraform, tflint'
        '--zsh:zsh plugins'
        '--all:enable all scopes'
        '--latest:use nixpkgs-unstable HEAD instead of the validated revision (unvalidated)'
        '--allow-unfree:allow unfree packages'
        '--unattended:skip interactive steps'
        '--skip-repo-update:skip the git fetch + fast-forward of the source repo'
        '--update-modules:update PowerShell modules'
        '--omp-theme:oh-my-posh theme name'
        '--starship-theme:starship theme name'
        '--remove:remove scopes'
        '--overlay:subscribe to an overlay: <repo>#<overlay>'
        '--help:show help'
        '-h:show help'
      )
      _describe 'setup flag' setup_flags
      ;;
    esac
    ;;
  prompt)
    if (( CURRENT == 3 )); then
      local -a prompt_cmds
      prompt_cmds=(
        'omp:set the oh-my-posh theme'
        'starship:set the starship theme'
        'list:list bundled and gallery themes'
        'help:show prompt help'
      )
      _describe 'prompt command' prompt_cmds
    elif (( CURRENT >= 4 )); then
      case "${words[3]}" in
      omp)
        _values 'theme' base nerd nerdplain powerline
        ;;
      starship)
        _values 'theme' base nerd omp_base omp_nerd
        ;;
      esac
    fi
    ;;
  self)
    if (( CURRENT == 3 )); then
      local -a self_cmds
      self_cmds=(
        'update:update nx itself (no packages touched)'
        'path:print the source repository path'
        'help:show self help'
      )
      _describe 'self command' self_cmds
    elif (( CURRENT >= 4 )); then
      if [[ "${words[3]}" == "update" ]]; then
        local -a update_flags
        update_flags=(
          '--force:force reset to origin'
        )
        _describe 'flag' update_flags
      fi
    fi
    ;;
  doctor)
    local -a doctor_flags
    doctor_flags=(
      '--strict:treat warnings as failures'
      '--json:JSON output'
    )
    _describe 'doctor flag' doctor_flags
    ;;
  esac
  if [[ $PREFIX == -* && "${words[2]}" != "setup" ]]; then
    local -a help_flags
    help_flags=('--help:show help' '-h:show help')
    _describe 'flag' help_flags
  fi
}
# compinit is owned by the user's shell config or a plugin - zsh-autocomplete
# defers its own to a precmd hook and skips it entirely if something else ran
# compinit first, which then leaves its Completions/ directory unscanned.
# Running compinit here would pre-empt that, so defer the registration to the
# first prompt: .zshrc has finished by then and whoever owns compinit has run
# it. Bootstrap compinit only if nobody else did - `compdef` is defined inside
# the compinit function file, it is not autoloadable on its own, so without
# this fallback a zsh with no framework (macOS default) gets no completion.
if (( ${+functions[compdef]} )); then
  compdef _nx nx
else
  _nx_compdef() {
    add-zsh-hook -d precmd _nx_compdef
    (( ${+functions[compdef]} )) || { autoload -Uz compinit && compinit -i }
    compdef _nx nx
    unfunction _nx_compdef
  }
  autoload -Uz add-zsh-hook && add-zsh-hook precmd _nx_compdef
fi
