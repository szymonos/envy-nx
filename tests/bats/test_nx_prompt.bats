#!/usr/bin/env bats
# Unit tests for `nx prompt` and the theme lookup in nix/configure/{omp,starship}.sh.
# The real configure scripts run against stub oh-my-posh and starship binaries.
bats_require_minimum_version 1.5.0

REPO_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"

setup() {
  TEST_DIR="$(mktemp -d)"
  export HOME="$TEST_DIR"
  NIX_BIN="$HOME/.nix-profile/bin"
  mkdir -p "$NIX_BIN" "$HOME/.config/dev-env"
  printf '{"repo_path": "%s"}\n' "$REPO_ROOT" >"$HOME/.config/dev-env/install.json"
  # keep a developer's real nix-profile prompt binaries out of reach
  export PATH="$NIX_BIN:/usr/bin:/bin"

  # shellcheck source=../../.assets/lib/nx.sh
  source "$REPO_ROOT/.assets/lib/nx.sh"
  nx() { nx_main "$@"; }
}

teardown() {
  rm -rf "$TEST_DIR"
}

# oh-my-posh as nix installs it: a profile symlink into a store path whose
# share/ holds the gallery themes.
_stub_omp() {
  local store="$TEST_DIR/store/oh-my-posh-1.0"
  mkdir -p "$store/bin" "$store/share/oh-my-posh/themes"
  printf '#!/bin/sh\nexit 0\n' >"$store/bin/oh-my-posh"
  chmod +x "$store/bin/oh-my-posh"
  printf '{"gallery": "atomic"}\n' >"$store/share/oh-my-posh/themes/atomic.omp.json"
  ln -s "$store/bin/oh-my-posh" "$NIX_BIN/oh-my-posh"
}

# starship knows one preset; any other name fails before the output is written,
# and an existing output file is replaced only with --force, as the real binary does.
_stub_starship() {
  cat >"$NIX_BIN/starship" <<'EOF'
#!/bin/sh
[ "$1" = "preset" ] || exit 0
[ "$2" = "--list" ] && { echo tokyo-night; exit 0; }
[ "$2" = "tokyo-night" ] || { echo "error: invalid value '$2'" >&2; exit 2; }
shift 2
force=false
while [ $# -gt 0 ]; do
  case "$1" in
  --force) force=true ;;
  -o) out="$2"; shift ;;
  esac
  shift
done
[ -e "$out" ] && [ "$force" = false ] && { echo "use --force to overwrite" >&2; exit 1; }
echo "# preset tokyo-night" >"$out"
EOF
  chmod +x "$NIX_BIN/starship"
}

@test "prompt omp installs a bundled theme" {
  _stub_omp
  run nx prompt omp nerd
  [ "$status" -eq 0 ]
  cmp "$HOME/.config/nix-env/omp/theme.omp.json" "$REPO_ROOT/.assets/config/omp_cfg/nerd.omp.json"
  [[ "$output" == *"Open a new shell"* ]]
}

@test "prompt omp installs a gallery theme from the nix store" {
  _stub_omp
  run nx prompt omp atomic
  [ "$status" -eq 0 ]
  grep -q '"gallery": "atomic"' "$HOME/.config/nix-env/omp/theme.omp.json"
}

@test "prompt omp fails on an unknown theme" {
  _stub_omp
  run nx prompt omp nosuch
  [ "$status" -eq 1 ]
  [[ "$output" == *"not found"* ]]
}

@test "prompt starship prefers the bundled theme over a preset" {
  _stub_starship
  run nx prompt starship nerd
  [ "$status" -eq 0 ]
  cmp "$HOME/.config/starship.toml" "$REPO_ROOT/.assets/config/starship_cfg/nerd.toml"
}

@test "prompt starship falls back to a starship preset over an existing config" {
  _stub_starship
  mkdir -p "$HOME/.config"
  echo "# mine" >"$HOME/.config/starship.toml"
  run nx prompt starship tokyo-night
  [ "$status" -eq 0 ]
  grep -q 'preset tokyo-night' "$HOME/.config/starship.toml"
}

@test "prompt starship leaves the current config alone on an unknown name" {
  _stub_starship
  mkdir -p "$HOME/.config"
  echo "# mine" >"$HOME/.config/starship.toml"
  run nx prompt starship nosuch
  [ "$status" -eq 1 ]
  [ "$(cat "$HOME/.config/starship.toml")" = "# mine" ]
}

@test "prompt refuses an engine that is not installed and names the setup command" {
  run nx prompt starship tokyo-night
  [ "$status" -eq 1 ]
  [[ "$output" == *"nx setup --starship-theme tokyo-night"* ]]
  [ ! -e "$HOME/.config/starship.toml" ]
}

@test "prompt without a theme name prints usage" {
  _stub_omp
  run nx prompt omp
  [ "$status" -eq 1 ]
  [[ "$output" == *"Usage: nx prompt omp <theme>"* ]]
}

@test "prompt rejects an option in place of a theme name" {
  _stub_omp
  run nx prompt omp --list
  [ "$status" -eq 1 ]
  [[ "$output" == *"Usage: nx prompt omp <theme>"* ]]
  [ ! -e "$HOME/.config/nix-env/omp/theme.omp.json" ]
}

@test "prompt uses the nix profile's engine when it is not on PATH" {
  _stub_omp
  PATH="/usr/bin:/bin"
  run nx prompt omp atomic
  [ "$status" -eq 0 ]
  grep -q '"gallery": "atomic"' "$HOME/.config/nix-env/omp/theme.omp.json"
}

@test "prompt warns when the other engine is installed too" {
  _stub_omp
  _stub_starship
  run nx prompt omp nerd
  [ "$status" -eq 0 ]
  [[ "$output" == *"nx setup --remove starship, or nx remove starship"* ]]
}

@test "prompt ignores an engine outside the nix profile" {
  mkdir -p "$TEST_DIR/sysbin"
  printf '#!/bin/sh\nexit 0\n' >"$TEST_DIR/sysbin/starship"
  chmod +x "$TEST_DIR/sysbin/starship"
  PATH="$PATH:$TEST_DIR/sysbin"
  run nx prompt starship nerd
  [ "$status" -eq 1 ]
  [[ "$output" == *"not installed"* ]]
}

@test "prompt list shows bundled and gallery themes per engine" {
  _stub_omp
  _stub_starship
  run nx prompt list
  [ "$status" -eq 0 ]
  [[ "$output" == *"bundled: base nerd nerdplain powerline"* ]]
  [[ "$output" == *"atomic"* ]]
  [[ "$output" == *"bundled: base nerd omp_base omp_nerd"* ]]
  [[ "$output" == *"gallery: tokyo-night"* ]]
}

@test "prompt list does not need the repo for an engine that is not installed" {
  printf '{"repo_path": "%s"}\n' "$TEST_DIR/gone" >"$HOME/.config/dev-env/install.json"
  mkdir -p "$HOME/source/repos/szymonos/envy-nx"
  run nx prompt list starship
  [ "$status" -eq 0 ]
  [[ "$output" == *"not installed (nx setup --starship-theme <theme>)"* ]]
  [[ "$output" != *"not an envy-nx repo"* ]]
}

@test "prompt list rejects an unknown engine" {
  run nx prompt list fish
  [ "$status" -eq 1 ]
  [[ "$output" == *"Unknown prompt engine: fish"* ]]
}

@test "prompt with no arguments shows each engine's theme file" {
  _stub_omp
  run nx prompt
  [ "$status" -eq 0 ]
  [[ "$output" == *"oh-my-posh"*"theme.omp.json"* ]]
  [[ "$output" == *"starship"*"not installed"* ]]
}

@test "prompt omp works when nx is sourced into zsh" {
  command -v zsh >/dev/null 2>&1 || skip "zsh not installed"
  _stub_omp
  run env HOME="$HOME" PATH="$PATH" NX_LIB_DIR="$REPO_ROOT/.assets/lib" \
    zsh -c "source '$REPO_ROOT/.assets/lib/nx.sh'; nx_main prompt omp atomic"
  [ "$status" -eq 0 ]
  grep -q '"gallery": "atomic"' "$HOME/.config/nix-env/omp/theme.omp.json"
}
