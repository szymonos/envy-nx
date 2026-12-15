#!/usr/bin/env bash
# Post-install oh-my-posh theme configuration (cross-platform, Nix variant)
# The theme is always at a fixed path (~/.config/nix-env/omp/theme.omp.json).
: '
# reconfigure with the existing theme
nix/configure/omp.sh
# set a specific theme
nix/configure/omp.sh base
nix/configure/omp.sh nerd
# set a theme from the oh-my-posh gallery
nix/configure/omp.sh atomic
# list bundled and gallery themes
nix/configure/omp.sh --list
'
# Shell rc files point to this path once; theme changes just replace the file.
set -eo pipefail

omp_theme="${1:-}"

info() { printf "\e[96m%s\e[0m\n" "$*"; }
ok() { printf "\e[32m%s\e[0m\n" "$*"; }
warn() { printf "\e[33m%s\e[0m\n" "$*" >&2; }

if ! command -v oh-my-posh &>/dev/null; then
  exit 0
fi

SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# The oh-my-posh gallery ships inside the nix store package.
omp_gallery_dir() {
  # resolve the symlink chain without GNU `readlink -f` (BSD readlink lacks -f;
  # on macOS the GNU coreutils that provided it are no longer installed)
  local omp_real _link
  omp_real="$(command -v oh-my-posh)"
  while [ -L "$omp_real" ]; do
    _link="$(readlink "$omp_real")"
    case "$_link" in
    /*) omp_real="$_link" ;;
    *) omp_real="$(dirname "$omp_real")/$_link" ;;
    esac
  done
  printf '%s/share/oh-my-posh/themes' "$(dirname "$(dirname "$omp_real")")"
}

if [[ "$omp_theme" == "--list" ]]; then
  printf 'bundled: %s\n' "$(ls "$SCRIPT_ROOT/.assets/config/omp_cfg" | sed -n 's/\.omp\.json$//p' | tr '\n' ' ')"
  printf 'gallery: %s\n' "$(ls "$(omp_gallery_dir)" 2>/dev/null | sed -n 's/\.omp\.json$//p' | tr '\n' ' ')"
  exit 0
fi

# macOS ships /bin/bash 3.2 (Apple's stance on GPLv3); oh-my-posh's bash init
# uses assoc-array syntax that 3.2 rejects, so the prompt would error on every
# bash session start. The renderer in .assets/lib/nx_profile.sh gates the eval
# on BASH_VERSINFO[0] >= 4, so bash sessions stay clean. Surface this once at
# install time so the user knows why their bash prompt looks plain. Probe
# /bin/bash directly (not $BASH_VERSINFO of this script) because by the time
# omp.sh runs, $PATH may already point at a nix-installed bash 5.x.
if [[ "$(uname -s)" == "Darwin" ]] && [[ -x /bin/bash ]]; then
  sys_bash_major="$(/bin/bash -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null || echo 0)"
  if [[ "$sys_bash_major" -lt 4 ]]; then
    warn "macOS /bin/bash is ${sys_bash_major}.x - oh-my-posh skipped in bash sessions."
    warn "  zsh and pwsh prompts work normally. To enable the prompt in bash too,"
    warn "  install a newer bash (e.g. 'brew install bash' or 'nix profile install nixpkgs#bash')"
    warn "  and start a fresh bash session."
  fi
fi

# -- Fixed theme path --------------------------------------------------------
OMP_CFG_DIR="$HOME/.config/nix-env/omp"
OMP_THEME="$OMP_CFG_DIR/theme.omp.json"
mkdir -p "$OMP_CFG_DIR"

# -- Install/update theme file -----------------------------------------------
if [[ -n "$omp_theme" ]]; then
  info "setting oh-my-posh theme to '$omp_theme'..."
  # 1. check repo's custom themes first
  # 2. fall back to the gallery in the nix store
  theme_src=""
  if [[ -f "$SCRIPT_ROOT/.assets/config/omp_cfg/${omp_theme}.omp.json" ]]; then
    theme_src="$SCRIPT_ROOT/.assets/config/omp_cfg/${omp_theme}.omp.json"
  elif [[ -f "$(omp_gallery_dir)/${omp_theme}.omp.json" ]]; then
    theme_src="$(omp_gallery_dir)/${omp_theme}.omp.json"
  fi
  if [[ -z "$theme_src" ]]; then
    warn "theme '$omp_theme' not found in repo or nix store"
    exit 1
  fi
  cp -f "$theme_src" "$OMP_THEME"
  ok "installed theme '$omp_theme' to $OMP_THEME"
elif [[ ! -f "$OMP_THEME" ]]; then
  # no theme specified and no existing theme - install default (base)
  if [[ -f "$SCRIPT_ROOT/.assets/config/omp_cfg/base.omp.json" ]]; then
    cp -f "$SCRIPT_ROOT/.assets/config/omp_cfg/base.omp.json" "$OMP_THEME"
    ok "installed default theme (base) to $OMP_THEME"
  fi
fi
