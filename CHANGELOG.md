# Changelog

All notable changes to this project will be documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

## [1.35.1] - 2026-12-28

### Fixed

- On macOS, `ca-bundle.crt` no longer lists a certificate twice when it is in both the Keychain and `ca-custom.crt`; the repeat made the system `curl` fail with `cert already in hash table`. Re-run `nix/setup.sh` to rebuild the bundle.

## [1.35.0] - 2026-12-23

The WSL install no longer depends on another repository: PowerShell 7 comes straight from Microsoft's installer, and the vendored `do-common` module gains a DNS-over-HTTPS resolver.

### Added

- The vendored `do-common` PowerShell module adds `Resolve-DnsOverHttps`, which resolves a DNS name over HTTPS to get around local or corporate DNS interception.

### Changed

- `wsl/wsl_install.ps1` installs a missing PowerShell 7 on the Windows host with Microsoft's installer directly, instead of cloning the `szymonos/powershell-scripts` repository.

### Removed

- The WSL bootstrap no longer sets up the Windows-side PowerShell profile, oh-my-posh, posh-git or the `do-common`/`do-win` modules on the Windows host.

## [1.34.3] - 2026-12-15

### Fixed

- `nx setup` with the nodejs scope no longer prints `npm cafile pin failed` on every run; the pin step called a helper its process could not see, so `~/.npmrc` was never written.
- The npm `cafile` pin is now written only when `ca-bundle.crt` verifies the corporate proxy, so rootless Linux, whose system store lacks the proxy root, no longer gets a pin that breaks npm.

## [1.34.2] - 2026-12-15

### Changed

- A first install that cannot download the validated nixpkgs revision now stops with an error instead of installing unvalidated nixpkgs-unstable HEAD; re-running setup retries the download.

### Fixed

- A setup or `nx upgrade` that cannot download the validated nixpkgs revision now retries once, then ends with a warning naming the revision still in use, the one not applied, and how to retry.
- Setup now keeps the nix error from that retry in `setup.log`, so the cause of a failed nixpkgs download survives the run.

## [1.34.1] - 2026-12-15

### Changed

- `/release-auto` no longer stops at a push gate: the phase-1 `resume` re-cuts, lints and pushes in one step, since auto mode refuses an agent approving its own push.
- `release.py resume --decision` takes the JSON inline, so every gate answer is one call an allow rule for the driver matches.
- `/release-auto` runs second-opinion in the background under Claude Code, with 1200 seconds per review pass instead of 540.
- `release.py integration` also reads every CI check on the PR, so a red docs build or hook run fails the release instead of it reading as merge-ready.
- `release.py` refuses to continue on a release branch another worktree renamed under the run, and names the `git branch -m` that restores it.

### Fixed

- `/release-auto` and `/review` find the review skills installed as the `toolsmith-review` plugin in Claude Code or Copilot CLI, not only in `~/.claude/skills/`, and a skipped review names every place it looked.

## [1.34.0] - 2026-12-15

Switching the prompt theme no longer means a full setup run: `nx prompt` swaps the oh-my-posh or starship theme in about a second, and starship gallery presets now work alongside the bundled themes.

### Added

- `nx prompt omp <theme>` and `nx prompt starship <theme>` switch the prompt theme in about a second, without running the full setup or any nix command.
- `nx prompt list` shows the bundled and gallery themes for each prompt engine, and `nx prompt` alone shows the installed engine and its theme file.
- `--starship-theme` accepts any starship preset (`tokyo-night`, `gruvbox-rainbow`, `pure-preset`, ...) besides the bundled themes, in `nx prompt` and `nx setup` alike.

### Changed

- Validated nixpkgs revision advanced to `9166c1c574e3` - built with every scope and installed end-to-end on Linux and macOS before landing.
- Bumped pinned pre-commit hooks (`ruff-pre-commit` v0.17.7, `cspell-cli` v10.7.0, `pre-commit-shfmt` v3.15.0-1) and refreshed transitive dependencies in `uv.lock`.

### Fixed

- Tab completion for `--omp-theme` and `--starship-theme` offers every bundled theme, adding `nerdplain`, `omp_base` and `omp_nerd`.

## [1.33.3] - 2026-11-20

### Fixed

- pwsh started directly on WSL, for example as a VS Code terminal profile, no longer crashes in PSReadLine on boots where `/run/user/<uid>` was not created.
- `wsl/wsl_setup.ps1` now enables linger for the default user, so systemd creates `/run/user/<uid>` on every boot; re-run it to fix existing distros.
- `nx doctor` now warns when `/run/user/<uid>` was missing at login and names the fix, `sudo loginctl enable-linger <uid>` with your uid filled in.

## [1.33.2] - 2026-11-20

### Fixed

- The `release-auto` recut now resets no further back than the branch's fork point from `main`, so commits `main` made after the last tag stay intact and the release PR no longer conflicts.
- `release.py push --done` refuses to label a PR that conflicts with `main`, naming the way to recover, instead of waiting for integration runs that never start.

## [1.33.1] - 2026-11-20

### Changed

- An unattended `nix/setup.sh --overlay` whose name another address already holds now replaces that subscription and warns, instead of stopping setup. Interactive runs and `nx overlay add` still refuse.
- The replaced subscription keeps its name, so its opt-outs stay and scopes the new source also provides are not reinstalled.

### Fixed

- The release tarball ships `.assets/fix/`, which the gcloud and Azure CLI installers call to set up certificates.
- An npm prefix set by `NPM_CONFIG_PREFIX` or `npm_config_prefix` is reported with the variable's name, instead of setup prompting on every run or claiming it removed the prefix.

## [1.33.0] - 2026-11-01

Overlays are now named sets of scopes in a repository's `overlays/<name>/` folders, subscribed by name with no manual clone or `git pull`; the organization overlay folder is folded into subscriptions.

### Added

- `nx overlay add <repo> [overlay...]` subscribes to overlays by name - from `github:<owner>/<repo>`, any https/ssh git URL or a local folder - with `--ref`, `--as` and `--all`, and applies them through `nx setup`.
- With no name, `nx overlay add` installs the only overlay or the one named `default`, offers a picker in a terminal, and refuses unattended; the choice is saved by name and never re-resolved.
- `nx overlay browse <repo>` lists a repository's overlays with the first line of each `README.md`, and `nx overlay remove` and `nx overlay update` drop or refresh subscriptions.
- `nix/setup.sh --overlay '<repo>#<overlay>'` (repeatable, `github:o/r/<ref>#k8s` or `<url>?ref=<ref>#k8s`) subscribes during setup, and `wsl/wsl_setup.ps1 -Overlay` passes each address through from Windows.
- Overlay scopes are named `<overlay>/<scope>`, one clone serves every overlay of a repository and ref, and files outside `overlays/` are shared by import or symlink; a symlink leaving the repository is refused.
- Every `nx setup` and `nx upgrade` fast-forwards each subscription and prints the incoming commits; a `shell_cfg/` change asks first, and an unreachable source keeps its previous copy.
- An address given with `--overlay` or `nx overlay add` counts as reviewed and must resolve: its shell config applies unattended, and a source that cannot be read stops setup before any scope changes.
- `nx scope remove <overlay>/<scope>` opts out of one overlay scope across updates, and so does `nx scope remove <scope>` for a scope an overlay header names; `nx scope add` takes either back.
- An overlay subscribed from a local folder, such as an image's `/opt/overlays`, runs its `hooks/post-setup.d` scripts; one fetched from git never does.
- `nx doctor` checks that every subscription has its copy and its source.

### Changed

- `nx scope remove`, `nx scope add`, `nx scope edit` and `setup.sh --remove` no longer refuse scopes an organization overlay provides; any overlay scope can be opted out of instead.

### Fixed

- Overlay post-setup hooks run with the trust-store variables the shell profile exports (`NODE_EXTRA_CA_CERTS`, `SSL_CERT_FILE`, ...), so `npm` or `pip` in a hook works behind a TLS-inspecting proxy.
- `nx scope add` and `nx scope remove` keep `allowUnfree` when they rewrite `config.nix`, instead of dropping it and turning unfree packages off on the next rebuild.

### Removed

- `NIX_ENV_OVERLAY_DIR`, `nix/setup.sh --overlay-dir`, `nx overlay set` and `nx overlay unset` - subscribe to the folder instead with `--overlay '<folder>#<overlay>'`; setup warns while the old setting is still there.
- `nx overlay list` and `nx overlay status` - plain `nx overlay` shows the subscriptions.
- The `overlay_dir` doctor check, replaced by `overlay_subscriptions`.

## [1.32.10] - 2026-10-31

### Changed

- `/release-auto` runs the Copilot round through `pr_review.py drive` and answers every thread with `settle`, so outdated threads are triaged and each resolved thread carries its reason.
- `/release-auto push --done` posts one `## Review decisions` comment with each review's model, time and credits; a failed post keeps the run, and the retry edits that comment.
- `/release-auto` audits the review rules again at the end of the review, catching rules added during the Copilot round and citing them by PR number.
- `/release-auto second-opinion` and `/review second-opinion` take `--caller`, so the review runs on the other model family from the agent's own.

## [1.32.9] - 2026-10-26

### Changed

- The PowerShell style rule covers two silent-success traps: an empty pipeline binding `$null` to a Mandatory array parameter, and a library dot-sourced under `SilentlyContinue`.
- CONTRIBUTING now says where a lesson goes, replacing the lessons ledger: a hook, a comment at the point of use, a path rule, a review rule or a decision record.

### Removed

- The `Codified-Learning:` trailer pipeline: the `codify_learnings.yml` workflow, the `check-learning-trailer` commit-msg hook and the `design/lessons.md` ledger.

## [1.32.8] - 2026-10-25

### Fixed

- `ca-bundle.crt` is now built on openSUSE (`/etc/ssl/ca-bundle.pem`), and an empty system CA file is no longer linked as the trust store.
- A `.crt` holding a whole chain in `.assets/certs/` now imports every certificate, not just the first, on both the setup and WSL paths.
- An unreadable `.crt`, or an apostrophe in a certificate's subject, no longer aborts setup.
- macOS keeps the previous `ca-bundle.crt` when one of the two Keychain exports fails, instead of replacing it with a partial bundle.
- `cert_intercept` no longer prints its variables in zsh, accepts URLs as well as hosts, and rebuilds the macOS `ca-bundle.crt` after adding certificates.
- `fix_azcli_certs.sh` and `fix_gcloud_certs.sh` write the certificate headers on a home without the deployed shell config.
- `wsl_certs_add.ps1` warns when installing, merging or linking certificates inside the distro fails.

### Removed

- The static certificate-region writer in `setup_profile_user.ps1`, which never ran once the managed `nix:certs` region existed.

## [1.32.7] - 2026-10-25

### Changed

- `/review` now runs a standing review to the end alone: `second-opinion` and the reviewer subagent read the whole shard, the agent triages every finding, and the user answers only the escalations, once.
- Review shards are re-split into fourteen that own every tracked file with its tests, and `check-arch-drift` fails a commit adding a file no shard owns.
- Review runs, decisions and cross-shard hand-offs are recorded in the committed `design/reviews/history.md`, replacing per-machine state and `design/reviews/accepted.md`.

### Removed

- The `/review act` and `/review fix` verbs and the fixer and verifier subagents; review fixes reach a PR through `/release-auto`.

## [1.32.6] - 2026-10-25

### Fixed

- `/release-auto` now points review-rule edits at `.github/copilot-instructions.md` instead of the `REVIEW.md` symlink, which Claude Code's write tools refuse to write through.

## [1.32.5] - 2026-10-25

### Changed

- `/release-auto` now audits `REVIEW.md` at the first gate and fixes stale rules before the release commits are cut; the gate payload's `audit_rules` flag is false, and the step skipped, when `REVIEW.md` or the `bootstrap-review` skill is absent.

## [1.32.4] - 2026-10-25

### Changed

- Copilot CLI setup turns on the footer quota display (`footer.showQuota` in `~/.copilot/settings.json`) when it is unset; an explicit `false`, other settings and a file that is not a single JSON object are left untouched.
- The weekly nixpkgs bump PR no longer edits `CHANGELOG.md`, so it cannot conflict with release work; the `check-changelog` hook exempts `nix/nixpkgs_rev.json`.

## [1.32.3] - 2026-10-25

### Fixed

- `make lint` and `make test-unit` no longer fail bats tests on machines with a global git `core.hooksPath`, such as a corporate hook that rejects every rebase.

## [1.32.2] - 2026-10-25

### Added

- `/release-auto <version> claude-review` adds Claude's `/code-review` after `/second-opinion` at the first gate, in Claude Code only.
- `/release-auto` hands `/second-opinion` the work's requirements ledger with `--requirements <file>`, so each review pass reports an unmet requirement; the fix review reuses it.

### Changed

- `/release-auto` runs `/second-opinion` at the first gate, before the commits are cut, so its fixes fold into the release commits instead of costing a push and a Copilot round.
- `/release-auto` triages review findings itself and asks the user only about escalations, once, at the end, and `push --done` posts the decisions to the PR as one comment.
- `/release-auto` runs one Copilot review round; when it fixes something, `/second-opinion` reviews those fixes instead of a second Copilot round.
- `/release-auto` retries a `gh` call whose connection dropped when repeating it is harmless, and a push made before Copilot was asked to review no longer spends the round.
- The project's review rules moved to `.github/copilot-instructions.md`, which Copilot code review reads; `REVIEW.md` links to it for `/second-opinion` and Claude Code Review.

### Removed

- `/release-auto` drops `review-policy.json`; its rules now live in the review rules every reviewer reads. The `second-opinion --files` rerun is gone too.

## [1.32.1] - 2026-10-24

### Changed

- PowerShell `grunrefresh` (aliases-git 1.25.0) fetches repositories in parallel and removes the worktree of a branch whose upstream is gone. It keeps worktrees with uncommitted changes, never-pushed branches and the worktree it runs from.
- `Get-AksCredential` (do-az 1.22.6) names the missing Azure Kubernetes Service Cluster User Role when access to the cluster is forbidden.
- The repository's Python tooling now targets Python 3.14.
- `/release-auto` runs its review steps only for the review skills installed in `~/.claude/skills/`: `second-opinion` adds the second-model review, `address-pr-review` the Copilot PR review. With neither installed, a release ends once it is pushed.

### Fixed

- Commands started from PowerShell on Linux no longer inherit pwsh's `LD_LIBRARY_PATH`, which made nix, `make lint` and tests run from `pwsh -nop` fail with ``version `GLIBC_2.43' not found``.
- Pressing Ctrl-C during `make lint` or `make test-unit` no longer leaves a bats file running, which kept the runner waiting for it to finish.
- `/release-auto <version> reopen` refuses uncommitted changes up front with an instruction to commit them, instead of failing later with a misleading CHANGELOG error.

### Removed

- The `second-opinion` and `address-pr-review` skills are no longer bundled; install them in `~/.claude/skills/`. The project's review brief moved to `.claude/REVIEW-BRIEF.md`.

## [1.32.0] - 2026-10-23

Overlays become an extension point an organization can build on: one overlay folder, for example one baked into a container image, now describes the whole environment, and a personal overlay still applies on top.

### Added

- Overlays work without manual wiring: every scope file in an overlay is installed on each setup run, and removing the file removes the scope.
- An overlay scope file can name the standard scopes it needs in a `# scopes:` header. Setup enables them like flags; a name dropped from the header is removed once, with its remove step.
- Overlay `hooks/post-setup.d/*.sh` scripts run after setup as separate processes, with fnm's Node (from `FNM_DIR` or `XDG_DATA_HOME`), gcloud, the nix profile and `~/.local/bin` on PATH. A failing hook only warns.
- `NIX_ENV_OVERLAY_DIR` and `~/.config/nix-env/local/` apply together. On a scope name clash the org overlay wins; a personal `shell_cfg/` file still replaces an org one.
- The organization overlay path is remembered: set it with `nx overlay set <path>` or `setup.sh --overlay-dir <path>`, drop it with `nx overlay unset`. `NIX_ENV_OVERLAY_DIR` still takes precedence.
- Scopes the org overlay provides can't be removed or edited around it: `nx scope remove`, `nx scope edit` and `setup.sh --remove` refuse them, nothing swaps its prompt engine, and adding one changes nothing.

### Changed

- `nx scope add` and `nx scope edit` now always use `~/.config/nix-env/local/`, even when `NIX_ENV_OVERLAY_DIR` is set.
- Setup now stops with an error when the organization overlay folder is missing or unreadable, instead of carrying on without the overlay.
- `nx overlay` shows both overlay directories, the standard scopes each header names, and post-setup hooks as active.
- helm moved from the `k8s_dev` scope to `k8s_base`. `k8s_dev` requires `k8s_base`, so `k8s_dev` users keep it.

### Fixed

- Overlay `shell_cfg/` files are now sourced at login. Setup copies them to `~/.config/shell/overlay/`, and the managed bash and zsh block loads them after the standard aliases.

## [1.31.4] - 2026-10-23

### Fixed

- `make lint` and `make test-unit` no longer hang when run from a terminal: the bats completion test no longer starts an interactive bash, which the terminal suspended.
- Bats tests now run with no controlling terminal, so a test that opens `/dev/tty` (an interactive shell, a prompt) fails fast instead of hanging; `make test-unit` uses the same runner as the hook.

## [1.31.3] - 2026-10-23

### Fixed

- Git commands that use the GitHub credential helper no longer print `complete: command not found` from PowerShell over SSH, for example in a Coder workspace.
- The managed bash profile and `completions.bash` now set up tab completion and the oh-my-posh or Starship prompt only in interactive shells. With `SSH_CLIENT` set, git's minimal bash still sources `~/.bashrc`; PATH and environment setup run there unchanged.

## [1.31.2] - 2026-10-22

### Changed

- Validated nixpkgs revision advanced to `f20cd90e28fe` - built with every scope and installed end-to-end on Linux and macOS before landing.

### Fixed

- `/second-opinion` now kills the whole Copilot process group when a review pass times out, so no orphaned reviewer keeps running.
- `/second-opinion` `run` now accepts absolute `--files` paths and rejects paths outside the repository; `check` no longer offers to write a brief that resolves outside it.

## [1.31.1] - 2026-10-15

### Added

- `/address-pr-review` `pr_review.py` gains `reply` to answer a review thread and `api` to run any `gh api` call with the same TLS-handshake retry.
- `/address-pr-review` and `/release-auto` now post the reason the user approved before resolving a review thread without a fix.

### Changed

- `/release-auto` now suggests a minor only when the release changes what ships to a user's machine; a release confined to agent skills, tests or CI stays a patch.

## [1.31.0] - 2026-10-13

The agent skills are refactored: `/second-opinion` reviews through three lenses, `/release-auto` picks up the driver fixes from its `/prepare-pr` sibling, and the shared review skills now come byte-identical from one upstream source.

### Added

- `/second-opinion` now reviews through three parallel lenses (logic, inputs, impact), includes uncommitted work, and picks `gpt-6-luna` or `gpt-6-sol` itself from the brief's trigger paths and the diff size.
- `/release-auto` `start` now rebases the branch onto the latest `origin/main`, and the phase-1 gate says why when it cannot.
- `/address-pr-review` threads now show their latest replies, and `resolve` takes several thread IDs in one call.

### Changed

- `/release-auto` `second-opinion` now runs `review_brief.py run` with the release notes as the author's stated intent; a missing Copilot CLI or an empty diff skips the layer.
- `/release-auto` and `/address-pr-review` now retry `gh` calls that fail before reaching GitHub, such as TLS handshake timeouts behind an intercepting proxy.
- `/release-auto` `push` now reports `fix_cycles_left`, a push that sends nothing no longer counts as a fix cycle, and every gate payload is also saved to `.release/gate.json`.
- `/address-pr-review` and `/second-opinion` are now vendored byte-identical from an upstream skills repo, so ruff skips them here.
- Validated nixpkgs revision advanced to `8edc0c72e3a3` - built with every scope and installed end-to-end on Linux and macOS before landing.

### Fixed

- `/release-auto` `recut` no longer fails on a file a branch commit added and the working tree deleted, and a failed recut keeps what was staged before the run.
- `/release-auto` no longer reports a branch that tracks `origin/main` as published, always pushes to `origin/<branch>`, and drops a stale tracking ref left by a remote branch deleted on merge.

### Removed

- The `grill-with-docs` and `slide-deck-builder` skills, no longer used in this repo.

## [1.30.0] - 2026-10-12

PowerShell kubectl aliases now tab-complete their arguments like plain `kubectl`.

### Added

- All 796 PowerShell kubectl aliases now tab-complete resource names, namespaces and flags through `kubectl __complete`, with `aliases-kubectl` synced to 0.15.0.

### Changed

- Validated nixpkgs revision advanced to `a322c65bf723` - built with every scope and installed end-to-end on Linux and macOS before landing.

## [1.29.2] - 2026-09-29

### Fixed

- Interactive setup no longer pauses to have you authorize the SSH key for SSO when the key is already on your GitHub account.

## [1.29.1] - 2026-09-29

### Fixed

- macOS: Docker containers under colima can see host paths again; the colima cert block now mounts your home directory alongside the certs dir. Run `colima restart` after the next setup run.
- macOS: setup now updates the colima cert block in profiles already started, instead of skipping them because `colima start` rewrote `colima.yaml` without the block's marker comments.
- Flag-adding aliases (`cp -iv`, `mv -iv`, `grep -i`, `rg --ignore-case`, and similar) are now defined in bash and zsh only for a human at a terminal, so agent shells no longer hang on prompts or search case-insensitively.

## [1.29.0] - 2026-09-28

Setup now handles GitHub end to end: an interactive run logs in to GitHub and registers the SSH key, including on WSL, where a fresh install previously finished with no GitHub login.

### Changed

- Interactive `nix/setup.sh` runs now register the SSH key with GitHub after logging in, then pause so you can authorize the key for your organization's SSO.
- `nix/setup.sh --unattended` now never logs in to GitHub or registers the SSH key; it still generates the key and adds github.com to `known_hosts`.
- WSL setup (`wsl/wsl_setup.ps1`, `wsl/wsl_install.ps1`) no longer runs `nix/setup.sh` unattended, so a fresh install logs in to GitHub and registers the SSH key before `-Repos` clones.
- Other WSL distros, set up later or in the same run, reuse the first distro's GitHub login and SSH key instead of asking again; an existing login in a distro is never overwritten.
- WSL setup passes the git name and email resolved on Windows to `nix/setup.sh`, so the in-distro git step does not prompt for them again.

### Deprecated

- `nix/setup.sh --register-ssh-key` does nothing now that registration is the default on interactive runs; it prints a warning and will be removed in a later release.

## [1.28.3] - 2026-09-28

### Changed

- Validated nixpkgs revision advanced to `3181085bfd08` - built with every scope and installed end-to-end on Linux and macOS before landing.

### Fixed

- First-run setup no longer hits the GitHub API rate limit (HTTP 403): every nix call now sends a github.com token from `GITHUB_TOKEN`, `gh auth token`, or `~/.config/gh/hosts.yml`.
- First-run setup now installs its base packages from the CI-validated nixpkgs revision (or a `nx pin set` revision) instead of the latest, unvalidated `nixpkgs-unstable`.

## [1.28.2] - 2026-09-26

### Fixed

- `nx upgrade` no longer re-runs the full setup: it upgrades packages and refreshes shell profiles, leaving gh and git identity, per-scope installers and PowerShell modules to `nx setup`.

## [1.28.1] - 2026-09-26

### Fixed

- Tab completion now offers `--help` / `-h` after every `nx` command and subcommand in bash, zsh and PowerShell.

## [1.28.0] - 2026-09-26

`nx upgrade` is now the one command that brings an install fully up to date, and every `nx` command explains itself with `--help`.

### Added

- Every `nx` command and subcommand accepts `-h` / `--help` and prints its usage, aliases and options; `nx setup --help` shows the full `nix/setup.sh` option list.

### Changed

- `nx upgrade` now brings everything up to date: it pulls the source repo, moves to the latest CI-validated nixpkgs revision, upgrades packages and refreshes shell profiles and tool configs.
- Without the source repo on disk, `nx upgrade` still upgrades packages in place, to the nixpkgs revision synced last.
- `nx setup` and `nix/setup.sh` now upgrade packages to the validated revision on every run; `--upgrade` is accepted with a warning, and `nx pin set` holds packages on one revision.
- `nx self update` now only updates nx itself: it pulls the repo and syncs the nx files without installing or upgrading anything.
- The setup summary reports `upgrade` instead of `reconfigure` for a run with no scope changes.

### Fixed

- A failed or interrupted `nix/setup.sh` restores the previous `flake.lock`, so the machine stays on the last working revision instead of a lock the profile never received.
- Pressing Ctrl-C during an in-place `nx upgrade` now stops it and restores `flake.lock`, instead of carrying on to the package upgrade.
- `nx pin remove` and `nx pin show` now say upgrades use the validated revision, not the latest nixpkgs-unstable.
- `nx self update` now exits non-zero when syncing the nx files fails, instead of reporting success after `Updated.`.
- `--help` no longer runs the command it is passed to: `nx rollback --help`, `nx gc --help` and `nx self update --help` used to roll back, collect garbage or update.

## [1.27.1] - 2026-09-26

### Added

- `/release-auto` finishes by labelling the release PR `test:integration` once nothing is left to push, and `release.py integration` waits for those runs and reports failed jobs.
- `release.py second-opinion` and `release.py copilot-review` run the two review layers, picking the model, requesting Copilot only when needed, and attaching a `review-policy.json` proposal to every thread.
- `release.py resume` gates before the recut on a CHANGELOG bullet over 40 words, or on sections that do not match the version bump, such as `Added` in a patch release.

### Changed

- `release.py push --done` refuses while review threads are open or HEAD is not pushed, instead of wiping the run and warning afterwards; `--force` finishes anyway.
- The `/release-auto` skill instructions are 59% shorter, with recovery steps moved to `references/recovery.md`.

### Fixed

- `/release-auto` no longer edits a merged PR when a branch name is reused; the release PR and the Copilot review now only target an open PR.
- `release.py` works from any directory in the repository, and its messages name the driver by a path that runs as written.

### Removed

- The unused `test_stats.py` and `extract_signals.py` release scripts, and the per-release copy of `review-policy.json`.

## [1.27.0] - 2026-09-26

New WSL distros now inherit Azure sign-ins from the default distro, so azure-cli and the Az PowerShell module work without signing in again.

### Added

- `wsl_setup.ps1` copies Azure credentials from the default distro into a new one, for both azure-cli (`~/.azure`) and the Az PowerShell module (`~/.Azure` context and its MSAL token cache files).
- Copied files are private to the user. Each tool's credentials are copied only when the target distro has none of them yet, so its own sign-in is never mixed with the copied one; a failed copy only warns.

## [1.26.1] - 2026-09-25

### Fixed

- `make test-unit` no longer stops at a zsh prompt when run from a terminal; `test_nx_zsh.bats` starts zsh with its line editor off, so it reads the test commands from stdin.
- Failing assertions in `test_nx_zsh.bats` and `test_nx_commands.bats` print their message instead of `fail: command not found`.

## [1.26.0] - 2026-09-25

New WSL distros now inherit package registry credentials, such as JFrog Artifactory, from the default distro, and CI validates on faster Linux runners and on macOS 26.

### Added

- `wsl_setup.ps1` copies `~/.netrc` from the default distro into a new one, like the GitHub CLI config, so JFrog Artifactory credentials read by uv, pip, curl and git need no manual setup.
- The copied `~/.netrc` is written with mode 600, and an existing `~/.netrc` in the target distro is never overwritten.

### Changed

- CI jobs averaging over a minute run on `ubuntu-latest` rather than the single-vCPU `ubuntu-slim`, where the parallel bats suite ran effectively serially; shorter jobs stay on `ubuntu-slim`.
- macOS CI jobs, including the release and nixpkgs bump gates, run on `macos-26` instead of `macos-15`, matching the macOS version the fleet runs.

## [1.25.0] - 2026-09-24

Playwright browser tests now run on any Linux host without root, and setup stops reporting a registered SSH key as missing.

### Added

- `playwright` scope (`--playwright`, pulls in `python`) installs the Playwright CLI as a uv tool. On macOS it takes the latest release and downloads its own Chromium.
- On Linux the `playwright` scope adds Nix-built Chromium that runs on any distro and in rootless containers without `playwright install-deps`, and exports `PLAYWRIGHT_BROWSERS_PATH` in bash, zsh and PowerShell.
- On Linux the Playwright CLI is pinned to the browsers' version, recorded in `$PLAYWRIGHT_BROWSERS_PATH.version`, so `playwright --version` shows the version a project must pin.

### Fixed

- Setup without `--register-ssh-key` no longer reports a registered SSH key as not registered. It now checks the key list on GitHub first and shows the opt-in hint only when the key is missing or the token cannot list keys.

## [1.24.0] - 2026-09-24

Overlay scopes can now ship tools that are not in nixpkgs, the overlay documentation matches what the code actually does, and `/second-opinion` picks a stronger reviewer only where the risk warrants it.

### Added

- `docs/customization.md` documents that an overlay scope file can build its own derivation, with a prebuilt-binary example, so an overlay can ship a tool nixpkgs does not carry.
- `design/overlay_catalog.md` proposes subscribing to overlays with one command, from a whole repository or from one directory of a curated catalog repository.

### Changed

- `/second-opinion` and `/release-auto` now review with `gpt-6-luna`, switching to `gpt-6-sol` via `review_brief.py model` when a diff touches a trigger path listed in `REVIEW-BRIEF.md` or is very large.
- The docs no longer claim an overlay can ship setup hooks. Setup reads hooks only from `~/.config/nix-env/hooks/`, and a `hooks/` folder in an overlay is ignored by design.
- `docs/customization.md` records that `NIX_ENV_OVERLAY_DIR` replaces `~/.config/nix-env/local/` instead of adding to it; personal packages from `nx install` are unaffected.
- `docs/customization.md` spells out the real team-overlay steps: `nx setup` copies cloned scopes, but each must still be enabled in `config.nix` before `nx upgrade` builds it.
- `design/enterprise_design.md` marks the "flake does not consume overlay scopes" finding as resolved and limits the tier split to policy enforcement.
- Refreshed transitive dev dependencies in `uv.lock` (`soupsieve` 2.10).

### Fixed

- `nx scope add` rebuilt a scope file from its package names, silently discarding hand-written Nix such as a derivation. It now refuses with a non-zero exit, even when `grep` is a shell function.
- `nx overlay` listed an overlay's hook scripts as if setup ran them. It now reports them as ignored and says where hooks run from.
- `nx scope add` no longer re-syncs the scope and triggers a rebuild when the package list did not change.
- The `/second-opinion` reviewer could load the skill itself and launch a nested review on another model; both skills now pass `--excluded-tools skill`.

## [1.23.1] - 2026-09-23

### Changed

- Refreshed transitive dev dependencies in `uv.lock` (`pymdown-extensions` 12.1).

### Removed

- `nx profile`, `nx doctor`, `setup_profile_user.zsh` and `nix/uninstall.sh` no longer recognize the pre-1.5 managed-block names `nix-env managed` / `managed env`.
- **Action required** only if you last ran setup on 1.4.x or older: delete the `nix-env managed` and `managed env` blocks from `~/.bashrc` / `~/.zshrc` by hand, then run `nx profile regenerate`.
- Post-install no longer removes the `do-linux` PowerShell module renamed to `do-unix` in 1.12.0; if it is still installed, remove it with `Uninstall-Module do-linux`.
- The `check-arch-drift` hook no longer supports `<!-- arch:count -->` markers; ARCHITECTURE.md now leaves exact test counts out of its prose, and `arch:max-lines` budgets are unchanged.

## [1.23.0] - 2026-09-22

### Added

- PowerShell profile setup now detects Homebrew (`/opt/homebrew`, `/usr/local`, `/home/linuxbrew/.linuxbrew`) and appends its `bin`/`sbin` to `PATH` in a `#region brew` block, so brew-installed tools resolve in pwsh.
- The brew paths are appended after nix rather than prepended like `brew shellenv`, so nix-managed tools keep precedence and no `brew` process runs at shell startup.

### Changed

- Validated nixpkgs revision advanced to `2e032a04454b` - built with every scope and installed end-to-end on Linux and macOS before landing.
- Bumped pinned pre-commit hooks (`ruff-pre-commit` v0.16.8, `markdownlint-cli2` v0.23.3) and refreshed transitive dependencies in `uv.lock`.

## [1.22.2] - 2026-09-15

### Changed

- Validated nixpkgs revision advanced to `02f5696b0e60` - built with every scope and installed end-to-end on Linux and macOS before landing.
- Refreshed transitive dev dependencies in `uv.lock` (`pymdown-extensions` 12.0).

### Fixed

- `wsl_distro_move.ps1` used the ternary operator with no `#Requires` statement, so Windows PowerShell 5.1 failed it with a parse error instead of a version message. It now pins `#Requires -PSEdition Core -Version 7.3`.
- `wsl_systemd.ps1`, `wsl_wslg.ps1` (ternary) and `wsl_network_fix.ps1` (`Join-String`) declared only `#Requires -PSEdition Core`, which still admits PowerShell 6.x where those constructs do not exist; all three now pin `-Version 7.3`.

## [1.22.1] - 2026-09-14

### Fixed

- `wsl_install.ps1` - removed `ErrorMessage` from the input parameters for PowerShell 5.1 compatibility.
- `wsl_restart.ps1` - removed obsolete `WSLService` service from the restart process.

## [1.22.0] - 2026-09-10

### Added

- WSL now supports `-StarshipTheme` end-to-end, matching the existing `-OmpTheme` path: `wsl_setup.ps1` forwards it through `Resolve-WslDistroScopes`/`Resolve-ScopeDeps` (implicitly adding the `starship` scope, same as `oh_my_posh`) and `Install-WslScopes` (forwarding `--starship-theme` to `nix/setup.sh`, the same script the macOS/Coder installer uses). Previously `-Scope starship` validated but did nothing on WSL - `starship` was already a valid, fully-implemented scope on the nix side, just never wired through the Windows-host orchestrator. `check_distro.sh` now also auto-detects an existing `starship` install, mirroring the `oh_my_posh` probe. `wsl_install.ps1` forwards `-StarshipTheme` too, skipping its default `-OmpTheme 'base'` when starship is requested instead, so the two don't collide with `nix/setup.sh`'s mutual-exclusivity check.

### Fixed

- `wsl_install.ps1` only forwarded `-Scope` to `wsl_setup.ps1` when the caller passed it explicitly, so a plain `wsl_install.ps1 -Distro <name>` forwarded no scope at all - not even `shell` - because the `,'shell'` append lived inside that same conditional. `Scope` is now always forwarded with `shell` appended, regardless of whether the caller specified one. `-OmpTheme` and `-GtkTheme` were also missing as parameters (`OmpTheme` was hardcoded to `'base'`) and `-SkipModulesUpdate` had no way to reach `wsl_setup.ps1`; all three are now forwarded, giving `wsl_install.ps1` full parameter parity with `wsl_setup.ps1`.
- The ad hoc `StringBuilder` command-string construction in `wsl_install.ps1` is replaced with a parameter hashtable, serialized to JSON in an environment variable and splatted by the child `pwsh` process. This removes the manual `Join-Str -SingleQuote` quoting for array/string values and makes forwarding a new parameter a one-line change.

## [1.21.2] - 2026-09-06

### Added

- `Get-KubectlApiResources` in the vendored `aliases-kubectl` module returns full API resource details (plural name, short names, API version, namespaced flag, kind) with `-Table`/`-Json`/`-Object` output modes and `-Name`/`-Kind`/`-ApiGroup`/`-Namespaced` filters, aliased as `kapi`. `Get-KubectlApiResourceShortNames` (`kapishorts`) now delegates to it instead of parsing `kubectl api-resources` output itself.

### Changed

- `Remove-GitMergedBranches`/`Remove-GitLocalBranches` in the vendored `aliases-git` module gain a `-NoFetch` switch, and `grunrefresh` passes it since the branch was already fetched earlier in the same command.
- Bumped pinned pre-commit hooks (`ruff-pre-commit` v0.16.6, `cspell-cli` v10.2.0) and refreshed transitive dependencies in `uv.lock`.

## [1.21.1] - 2026-09-01

### Fixed

- `completions.zsh` no longer runs `compinit` at source time, which had broken `zsh-autocomplete` for every zsh user since 1.4.0 by making it skip its own `compinit` and leave the `_autocomplete__*` helpers undefined.
- `compdef _nx nx` now registers from a one-shot `precmd` hook, after `.zshrc` has finished and whoever owns `compinit` has run it. `completions.zsh` bootstraps `compinit` itself only when nothing else did (stock zsh, the macOS default).
- `_nx_render_nix_block` now emits a `# :compinit` guard after the zsh plugin block, so the `fzf`, `uv`, `uvx` and `kubectl` completion snippets stop printing `command not found: compdef` on a framework-less zsh.
- `_nx_render_nix_block` now sources `completions.zsh` after the `# :zsh plugins` block. `precmd` hooks fire in registration order, so sourcing it first re-introduced the same race.
- `_nx_render_nix_block` now emits `unset _comp_setup _comp_dumpfile` before sourcing `zsh-autocomplete`, so an earlier `compinit` from SDKMAN or Docker Desktop cannot make it skip its own run.
- Zsh completion tests now assert `_comps[nx]` is actually bound across three `compinit` orderings, instead of only that the file sources cleanly.

## [1.21.0] - 2026-08-31

Two silent failures, both found by looking rather than by being reported. The weekly
cross-version upgrade walk had been cancelled at its runner's execution cap for ten
consecutive weeks - validating nothing, and saying nothing. And `ARCHITECTURE.md`, the
file every contributor and agent is told to read before changing a subsystem, had
drifted: dead file paths, stale counts, and review charters naming files that no longer
exist. Both now fail loudly.

### Added

- `check-arch-drift` pre-commit hook fails the commit when an agent-facing design doc names a repo path that no longer exists.
- The same hook checks stated numbers against the tree: `<!-- arch:max-lines <path> <max> -->` budgets and `<!-- arch:count <path> '<regex>' <n> -->` claims.
- A design proposal names files that do not exist yet by definition, and opts out of the path check with `<!-- arch-drift: proposal -->`.
- `WALK_DRY_RUN` prints the upgrade walk's resolved tag list and exits, so a floor/window pair can be previewed without running it.

### Changed

- The upgrade walk keeps every patch of the newest N minor lines and only the oldest patch of older lines (`WALK_WINDOW`, default 3, input `patch-window`). 31 tags become 19.
- The upgrade walk runs on `ubuntu-latest` rather than `ubuntu-slim`, and its default floor rose from `v1.5.0` to `v1.10.0`.

### Fixed

- The weekly upgrade walk had been cancelled at ~15.5 minutes on every run since 2026-06-22, ten weeks validating nothing, once patch releases pushed it past the runner's execution cap.
- The upgrade walk paid a live `git ls-remote` per iteration: the old-version install ran on a named branch and missed the detached-HEAD short-circuit. It now passes `--skip-repo-update`.
- `WALK_FLOOR` filtered an explicitly requested `WALK_VERSIONS`, and an empty walk exited 0 - green having tested nothing. An empty version list is now a hard failure.
- `ARCHITECTURE.md` §7.10 listed the deleted `env_block.sh` in the interactive-shell file scope and omitted `nx_doctor.sh`, contradicting `tests/hooks/_file_scopes.py`, its own stated source of truth.
- `ARCHITECTURE.md` §3h cited `design/wsl_setup_modularization.md`, which was never committed, and the §13 runtime-layout table still carried the deleted `.assets/lib/env_block.sh`.
- Review charters named files that do not exist - three `pwsh_cfg/` entries in `config-templates.md`, `env_block.sh` in `certs.md`. A dead row makes that shard silently under-review.
- `CQ-001` item 3 targeted `.assets/lib/env_block.sh`, whose migration code went with the file; the item is dropped and the entry's scope corrected to 8 hunks across 7 files.
- Stale counts in `ARCHITECTURE.md`: `nx.sh` was described as ~211 lines when it is 413, and `WslSetupPhases.Tests.ps1` was credited with 52 unit tests rather than 56.

## [1.20.0] - 2026-08-30

Users no longer track `nixpkgs-unstable` HEAD. The flake still follows unstable, but
`nx upgrade` and a fresh install both resolve to a revision this repo has built with
every scope and installed end-to-end on Linux and macOS. Upstream CI validates nixpkgs
against nixpkgs' own tests, not against these scope combinations - which is how the
v1.19.4 `bin/kubectl` collision passed upstream and still reached users.

### Added

- `nix/nixpkgs_rev.json` records the nixpkgs revision users install, and `bump_nixpkgs_rev.yml` advances it weekly - but only after that revision has built every scope and completed a real `setup.sh` install on both Linux and macOS.
- `nx upgrade --latest` (and `nix/setup.sh --latest`) opts out of the validated revision and takes `nixpkgs-unstable` HEAD.
- `nx doctor` check `nixpkgs_rev` reports a machine running behind the validated revision, and surfaces an upgrade that failed and rolled back.
- `tests/nix/build_scope_env.sh` accepts `--rev` / `--latest` to build a candidate revision rather than the validated one.
- `/release-auto`'s push gate reports `review_coda` and accepts `{"review": true}` to enable the review coda on a run started with `--skip-review`. One-way: omitting it never disables an enabled coda.

### Changed

- **`nx upgrade` now means "move to the latest *validated* nixpkgs", not "move to the latest nixpkgs".** Upgrades lag upstream by up to a week by design; that lag is the gate. `nx upgrade --latest` restores the old behaviour.
- A first install now locks the validated revision before `nix profile add` runs, so it is gated too - previously only upgrades resolved a revision explicitly and a fresh install always took HEAD.
- `nx upgrade` refuses to move backwards: if the validated revision is older than what is already locked (the state left by `--latest` while the weekly bump is blocked), it reports and does nothing. `nx pin set <rev>` still goes back deliberately.
- `test_scope_env.yml` dropped its weekly schedule; detecting `nixpkgs-unstable` drift is now the bump workflow's job. Its PR trigger stays - it varies the repo against a fixed revision, which the bump gate never covers.
- `/release-auto` keeps the commit plan across a wipe as `commit-plan.prev.json` and seeds the next `start` from it, so `start --reopen` edits a plan instead of re-deriving every group.
- Bot workflows commit as `github-actions[bot]` rather than an invented `noreply@github.com` identity, which a ruleset requiring extra approval for unattributed changes would charge a second review for.

### Fixed

- `nx pin set <rev>` now actually pins. `nix flake lock` takes the flake path positionally and has no `--flake` option, so every pin attempt errored and the fallback warning swallowed it, silently leaving the old lock in place.
- A release could finish with PR review threads still open, because `pr_review.py state` hides every thread a coda re-push flipped to `isOutdated`. `pr_review.py unresolved` now lists them all, and `push --done` re-runs that check and warns.
- `release.py start --reopen` no longer dies on `check-changelog`. It lints with `lint-diff`, since a reopen's CHANGELOG entry already sits under its version heading and leaves `[Unreleased]` empty - the same false positive the skill warns agents about.
- `release.py push --done` on an already-finished release is a no-op instead of failing with `no .release/state.json` - the documented last step is meant to be run unconditionally.
- A failed `nix profile upgrade` no longer leaves `flake.lock` naming a revision the profile never received. The lock is snapshotted before the update and restored on failure, so the machine stays on the revision that was working.
- Broken links in the published docs. A relative link out of `docs/` returned 404 (`mkdocs.yml` sets `docs_dir: docs/`), and the lessons-ledger link pointed at a repo readers cannot reach; both now use resolvable URLs.

## [1.19.4] - 2026-08-28

### Added

- `make test-scope-env` builds the nix env with every scope enabled at once and verifies each scope's declared `# bins:`, catching `buildEnv` collisions between packages that no per-scope CI job installs together.
- `test_scope_env.yml` runs that check on PRs touching the scope definitions or the flake, and weekly - the flake tracks `nixpkgs-unstable`, so a collision can appear with no repo change.

### Fixed

- `nix profile upgrade` no longer aborts with a conflicting-subpath error on `bin/kubectl` whenever `k8s_ext` is installed - nixpkgs' `minikube` ships `bin/kubectl` as a symlink to itself.
- `nix/flake.nix` demotes bundler packages named in `collisionLowPrio` with `lib.lowPrio`, across scopes and `nx install` alike, so the standalone tool wins the colliding file and the bundler still installs.
- `nx doctor --strict` no longer fails for the `zsh` scope, which installs plugins only - `# bins: zsh%` now marks the binary as system-provided. `distrobox` gained the `(external-installer)` sentinel.
- Decision record `0010` and a `### Collision resolution` section in `docs/architecture.md` record when to reach for `lib.lowPrio` and why `ignoreCollisions` stays off.

## [1.19.3] - 2026-08-28

### Fixed

- `Connect-AzAccount` browser login now works without manual setup in headless Coder sessions. Linux profile setup disables WAM regardless of Az installation order and supplies `DISPLAY` only when `wslview` is the only viable opener.
- Coder documentation now covers forwarding Az PowerShell's localhost callback, including its `8400-8999` fallback range.

## [1.19.2] - 2026-08-27

### Fixed

- `wsl_setup.ps1` no longer aborts on a machine with no WSL distros installed - the state every first-time user starts from. With nothing installed, `wsl.exe --list --verbose` prints a status line instead of a `NAME STATE VERSION` table, so `Get-WslDistro`'s header match fails and it returns an empty list; PowerShell unwraps that through `| Where-Object` to `$null` rather than `@()`, which fails the `Mandatory` bind on `Install-WslDistroIfMissing -InstalledDistros` with `Cannot bind argument to parameter 'InstalledDistros' because it is null` - aborting on the very call that would have installed the distro. `[AllowEmptyCollection()]` was already on the parameter, but it admits `@()`, not `$null`. Both `$lxss` assignments are now wrapped in `@(...)`, and `InstalledDistros` gained `[AllowNull()]` on `Install-WslDistroIfMissing` and `Get-WslGhConfigFromDefault` so a null from any future caller degrades instead of throwing.
- `wsl_setup.ps1` now fails loudly when a just-installed distro is absent from the WSL registry. `Get-WslDistro -FromRegistry` finding nothing left the `process` block's `foreach` with an empty sequence, so the script exited 0 having configured no distro; it now logs the phase and exits 1.

## [1.19.1] - 2026-08-22

### Added

- Tests for `validate-scopes` and `check-skills`, the two pre-commit hooks 1.19.0 shipped without any (`tests/bats/test_validate_scopes.bats`, 22 cases; `tests/bats/test_check_skills.bats`, 27 cases). Each `validate-scopes` case builds a miniature repo - `scopes.json`, scope `.nix` files, a configure dir and a `bootstrap.sh` carrying all three CLI surfaces - with the hook's module paths redirected at it, so a case can break exactly one surface and assert the resulting message. Both deliberate flag exceptions are covered, and each is shown to stop applying the moment its premise does: an inert scope that gains either a package list or a `nix/configure/<scope>.sh` immediately requires a flag, and a third prompt scope needs only an `--all` skip rather than a hook edit. `check-skills` covers every rule it enforces, including the argument-placeholder-as-`<scope>` defect that motivated the hook and the boundaries at 64 and 1024 characters.
- End-to-end coverage of `nix/uninstall.sh` phase 1 (`tests/bats/test_uninstaller.bats`). The file previously exercised only the `_rm` helper, leaving every step that decides *what* to delete unverified - including 1.19.0's own sweep of `~/.cache/oh-my-posh` and the pwsh `ModuleAnalysisCache-*` / `StartupProfileData-*` caches that embed `/nix/store` paths. Six cases run the real script under `--env-only` against a throwaway `HOME`; `nix` is stubbed because step 1h shells out to `nix profile remove nix-env` whenever nix resolves on PATH.
- Coverage for the macOS login-shell shim (`tests/bats/test_profile_migration.bats`). `uname` is stubbed so the Darwin-only path runs on Linux CI, asserting the shim is written on macOS and not on Linux, that a `~/.bash_profile` already sourcing `.bashrc` is left alone, and that regenerating twice does not duplicate the block.

### Fixed

- macOS login bash now loads the managed blocks. bash reads `~/.bashrc` only for interactive *non-login* shells, but macOS Terminal starts bash as a login shell, which reads `~/.bash_profile` - and macOS ships neither that file nor a shim that sources `~/.bashrc`. Both blocks were therefore rendered and never sourced, so a macOS user whose login shell is bash got no `PATH` entries, no nix profile and no cert variables (`REQUESTS_CA_BUNDLE`, `SSL_CERT_FILE`, `CURL_CA_BUNDLE`, ...). `_nx_profile_regenerate` now upserts a `nix:bash_profile` block on Darwin only, holding a guarded `. "$HOME/.bashrc"`, and skips the file only when it already *sources* `.bashrc` - a bare mention in a comment does not count - so a user's own shim is never doubled. Both uninstall paths remove the block, and delete the file only when the shim was theirs and was all it held: an empty `~/.bash_profile` is deliberate on macOS, where bash reads the first of `.bash_profile`, `.bash_login` or `.profile`, so an empty one suppresses `.profile` and has to survive an uninstall. zsh needs no counterpart - it reads `~/.zshrc` for every interactive shell, login or not - and pwsh has a single `$PROFILE` with no login/interactive split.
- Tilde-shortened paths no longer print a literal backslash on macOS. `"${var/#$HOME/\~}"` keeps the backslash under bash 3.2, the only bash macOS ships, so install and cert output read `Regenerated \~/.bashrc`; bash 5 and zsh strip it, which hid the glitch on Linux and WSL. Tilde expansion does not happen inside double quotes, so the escape was never needed - all eight sites across `nx_profile.sh`, `certs.sh` and `functions.sh` now use a bare `~`. Cosmetic only; no path was ever built from these strings.
- `validate-scopes` no longer accepts a `# bins:` comment with nothing after it. The pattern was `^# bins:\s+\S`, and `\s` matches a newline, so an empty `# bins:` passed whenever the following line began with a non-space character - always true, since that line is the scope's Nix expression. It now uses `[ \t]+`, keeping the match on one line. No committed scope file relied on the hole.

## [1.19.0] - 2026-08-22

A periodic review of the root-scope Linux installers, and the backpressure to stop its findings coming back. The review found sixteen defects, eleven of which were two shapes copy-pasted across sibling installers: a network fetch with TLS verification disabled or unpinned, and a distro `case` with no `*)` arm that exited 0 having installed nothing. Both are now enforced by pre-commit hooks, so the next installer inherits the rule instead of the bug. Three of the fixes are load-bearing for anyone provisioning a fresh machine: `download_file` no longer disables TLS verification on the path that installs an apt signing key, and `linux_setup.sh` no longer dies on a host without `jq` or without systemd. A second, smaller theme came out of installing this release on a fresh machine: `nix/setup.sh` validated its flags tenth, after a repo pull and a nix profile install, so a typo cost minutes and filed a failed install record - it now validates first, suggests the flag you meant, and `validate-scopes` keeps the CLI surface tied to `scopes.json`.

### Added

- **A Docker smoke test for the `linux_setup.sh` entry point** (`.assets/docker/Dockerfile.test-linux-setup`, `make test-linux-setup`). `Dockerfile.test-nix` covers `nix/setup.sh` on a host where Nix already exists, so nothing exercised the system-prep path that installs base packages, Nix itself and the jq bootstrap. The fixture is `ubuntu:24.04` with only `sudo` and `ca-certificates` preinstalled, and it hard-fails if jq ever turns up preinstalled - otherwise a bootstrap-ordering regression would silently stop being tested. It asserts jq resolves to a nix path, that key binaries are present, and that `install.json` records `entry_point=linux`, `status=success`, `phase=complete`. The scope list includes `oh_my_posh` so the scope-to-flag translation is covered (`--omp_theme` alone would not - it never adds the scope), and the whole entry point runs a second time: the first run installs the prompt, so `check_distro.sh` then auto-detects it and adds a scope nobody asked for, which is the state-dependent path a pristine container cannot reach on a first run and the one every real re-run takes.

- **Two pre-commit hooks turning the `system-installers` review's two recurring defect shapes into mechanical backpressure.** Eleven of that cycle's sixteen findings were one of these two, replicated across sibling installers by copy-paste, and neither is catchable by shellcheck. `check-distro-case-arm` (`tests/hooks/check_distro_case_arm.py`) requires a non-empty `*)` arm in last position on every `case` whose subject is a distro variable. Its scope is deliberately **content-based**, not directory-based: the pre-commit filter is every shell file in the repo and the hook itself decides, by whether the file assigns a variable from a distro-id alternation group, so a new installer cannot escape the rule by living outside `.assets/provision/`. It does *not* check that all six distro arms are present — `install_docker.sh` omits alpine on purpose. Suppress with `# distro-case-ok: <reason>` on the `case` line; the reason is mandatory. `check-curl-tls` (`tests/hooks/check_curl_tls.py`) requires `--proto` and `--tlsv1.2` on every *executing* curl/wget fetch under `.assets/` and `nix/`. `--proto-redir` is not required — `--proto` already constrains the redirect hops. The check is on the *value* (`--proto '=https'`), not merely the flag's presence, and a fetch carrying `-k`/`--insecure` is rejected outright however many other flags it has — that being the exact defect the release removes — including when the flag set reaches curl through a variable. Most of the design is the false-positive surface: comments, the `: '...'` runnable-examples block, strings passed to `err`/`printf`, package names in installer arms, existence probes (`command -v curl`, `for cmd in curl jq tar`) and alias definitions are all skipped, a quoted string only counts as executing when it is the argument of an exec-ish `-c "..."`, flag sets held in a variable are resolved before reporting, and indirect fetches through `download_file` are left to the one compliant call site in `helpers.sh`. Genuine probes suppress with `# tls-probe-ok: <reason>`.

- **A `check-skills` hook validating `SKILL.md` frontmatter against the Claude Skills spec** (`tests/hooks/check_skills.py`). Runtimes disagree about enforcement, so an over-spec skill fails asymmetrically and invisibly: Claude Code loads it anyway, GitHub Copilot CLI silently drops the whole directory on sync. The hook checks that frontmatter parses, that `name` matches `[a-z0-9-]+` within the length cap and uses no reserved word, that `description` is present and within its cap, and that neither field contains an XML tag. Two committed descriptions tripped it on its first run - `/release-auto` and `/review` both spelled their arguments as `<...>` placeholders - and now use prose, keeping every trigger phrase intact.

### Changed

- **`linux_setup.sh` now probes TLS before installing anything and refuses to continue when verification fails.** Behind a TLS-intercepting proxy the nix installer fetch dies with `curl: (60) self-signed certificate in certificate chain`; because apt is plain HTTP, on debian/ubuntu that happened only *after* a full system upgrade and base-package install, leaving a half-provisioned box with no rollback, while https-based package managers failed earlier with an error naming the mirror rather than the certificate. The probe reuses `.assets/check/check_ssl.sh` and names `wsl/wsl_certs_add.ps1` as the fix. Only direct invocations were affected - `wsl/wsl_setup.ps1` already probes and installs the chain before delegating. Only an explicit `false` aborts; `unknown` (no probe tool installed yet) does not.
- **`nix/setup.sh` now rejects an unknown flag before it does any work.** `phase_bootstrap_parse_args` runs tenth - after the repo refresh, the cert sync, the `~/.config/nix-env` write and the nix install of jq - because it calls `scope_add` and reads `VALID_SCOPES`, both from `scopes.sh`, which needs jq. A mistyped flag therefore surfaced only after minutes of provisioning, and the EXIT trap recorded it as a failed install. The flag list itself has no dependencies, so recognition is now split from application: `phase_bootstrap_validate_args` runs first, ahead of the trap, and exits 2 leaving no install record, no log and no env dir. A near-miss gets a suggestion - a dropped leading dash (`-omp-theme`) or the underscore spelling `linux_setup.sh` takes (`--omp_theme`). Splitting means two copies of the flag list; `tests/bats/test_setup_args.bats` harvests the `case` arms out of the source and asserts set equality in both directions, so neither can gain a flag the other lacks.

- **`validate-scopes` now checks that `scopes.json` and `nix/setup.sh`'s CLI agree.** The hook already cross-checked scope definitions against `nix/scopes/*.nix`, but nothing tied them to the flags users actually type, so a new scope could ship unreachable from the command line. It now requires every scope to appear in all three surfaces - the `parse_args` case arm, `NX_SETUP_FLAGS` and the `--help` text - and rejects a flag naming no real scope. Both intentional exceptions are derived from the code that creates them instead of listed in the hook: prompt scopes come from the `--all` arm that skips them, and scopes inert in the nix path (no packages *and* no `nix/configure/<scope>.sh`) are read off disk. `distrobox` is the only one of the latter; `conda` and `gcloud` have empty package lists but real configure scripts, so both stay required. The hook now also runs when `bootstrap.sh` changes.

### Fixed

- **`linux_setup.sh` aborted the entire run when a shell prompt was already installed.** It forwards every resolved scope to `nix/setup.sh` as `--<scope>`, but `oh_my_posh` and `starship` have no such flag - they are reachable only through `--omp-theme` / `--starship-theme`, which add the scope internally, and `nix/setup.sh --all` skips exactly those two for the same reason. `check_distro.sh` auto-detects both from an existing binary in `/usr/bin` or `~/.nix-profile/bin`, so once a prompt was installed every subsequent run died with `Unknown option: --oh-my-posh` - after the system upgrade, base packages, Nix and all root-scope installers had already run. Both scopes are now skipped when building the delegation arguments. The Docker smoke test could not catch this: it runs on a pristine container where the auto-detection has nothing to find, so the fixture never produced the scope.

- **The Docker smoke targets reported success when the build failed.** `test-nix` and `test-linux-setup` ended their recipe with `docker build ... ; $(CLEANUP_ROOT_CERT)`, so the `rm` that removes the intercepted root cert became the recipe's final command and its exit status became make's. A failed `docker build` therefore produced a green `make test-nix`. Observed directly while developing the new target: a build that aborted with `ERROR: failed to build` still exited 0. Both targets now capture the chain's status before cleanup and re-exit with it, matching the pattern `test-upgrade-walk` already used, and image removal no longer flips a passing run to failed.

- **`linux_setup.sh` could not complete on a host without systemd.** It invoked `install_nix.sh` with no arguments, which always performs a daemon (multi-user) install; that leaves `/nix` owned by root and relies on a `nix-daemon` that never starts where there is no systemd. The run then died in the jq bootstrap with `opening lock file /nix/var/nix/db/big-lock: Permission denied`, after base packages and Nix were already installed - a partial state with no rollback. `install_nix.sh --no-daemon` already existed for exactly this case ("for Coder/containers", per its own examples block) but no caller could reach it. `linux_setup.sh` now runs the same `pidof systemd` probe `install_nix.sh` uses internally and passes `--no-daemon` when systemd is absent, giving the invoking user an owned store.

- **A bats suite pinning `linux_setup.sh`'s fatal/tolerant split** (`tests/bats/test_linux_setup_tolerance.bats`). Which installer invocations abort the run and which are warned past was gotten wrong twice in the `system-installers` cycle, and nothing guarded it: the script has no `_io_*` seam, no CI workflow invokes it, and shellcheck's SC2015 on the `A && B || warn` chain is info-level, below the hook's `--severity=warning`. Thirteen cases run the real script against a fixture tree with `sudo`, `check_distro.sh` and `nix/setup.sh` stubbed, asserting that `install_base.sh`/`install_nix.sh` stay fatal, that the four optional scopes are tolerated and recorded as `status=partial`, that a fatal failure after a tolerated one keeps the real cause, and that a failed `install_podman.sh` still prevents distrobox being layered on a missing runtime. Mutation-tested: refactoring the podman/distrobox chain into two independent guards, making `install_base.sh` tolerant, and dropping the `partial` branch each turn the suite red. The suite skips on macOS, where `linux_setup.sh` sources `/etc/os-release` and cannot run at all.

- **The cspell hook was silently inert inside agent worktrees.** The upstream `cspell-cli` pre-commit hook defaults to `--gitignore`, which resolves every path against `.gitignore`. Agent worktrees live under `/.claude/worktrees/`, which is gitignored, so a run inside one checked **zero files and reported Passed** — a `.md` containing a plain misspelling passed the gate. Because worktree isolation is how review-cycle fixers run, the spelling check had been effectively disabled for all of them, and a red gate reached review as green more than once. The hook now overrides `args` to drop `--gitignore`, keeping `--files` last so pre-commit still appends the paths. Nothing is lost: pre-commit only ever passes tracked files, which are never gitignored.
- **`install_gcloud.sh` resolved the SDK version over an unguarded TLS connection.** `curl -fsSL "$metadata_uri"` fetched `https://dl.google.com/dl/cloudsdk/channels/rapid/components-2.json` without `--proto '=https' --tlsv1.2`, and the `.version` it returns builds the tarball URL that is then downloaded, extracted and executed — the one fetch in the file that the earlier TLS pass did not reach, because it does not go through `download_file`. Flags added. The three DNS-timing probes in `fix_wsl_dns.sh` got them too; the URL there is a literal `https://google.com`, so the guard is free. The genuine exceptions are now annotated `# tls-probe-ok:` rather than left looking like oversights: `_io_curl_probe` and `_io_curl_probe_insecure` in `nix/lib/io.sh`, the insecure retry in `nx_doctor.sh`'s cert-bundle check, and the two connectivity probes in `check_ssl.sh` all take a user-overridable probe URL that may legitimately be `http://`, and in the two insecure ones the `-k` is load-bearing — it is precisely what distinguishes "TLS cert rejected" from "endpoint unreachable".
- **The distro `case` statements the previous pass missed now fail loudly.** That pass guarded one case per installer but not its sibling — `install_podman.sh` and `install_zsh.sh` got a `*)` arm on the *install* case, `install_distrobox.sh` and `install_docker.sh` on the *detection* case — and `install_gh.sh` was skipped entirely. The asymmetries were not live bugs (whichever case runs first exits on an unknown distro), but `install_gh.sh` was: on any distro outside the supported six it printed "installing github-cli", installed nothing and returned 0, having also skipped the `/etc/apt/keyrings` signing-key install that its apt source names as `signed-by=`. All six cases now end in the same byte-identical `*)` arm as the rest of the installers. `vim_setup.sh global` was destructive rather than merely silent: `sudo rm -fr ~/.vim ~/.vimrc /root/.vim /root/.vimrc /etc/vimrc.local /etc/vim/vimrc.local` ran *before* a case with only `fedora` and `debian | ubuntu` arms, so on alpine, arch and opensuse it wiped both the user's and root's vim configuration and then installed nothing. The removal moved into the arms that reinstall (`_vim_purge_global`), and an unsupported distro exits 1 before anything is deleted. `check_ssl.sh` and `fix_azcli_certs.sh` keep their fall-through deliberately and now say so with a `# distro-case-ok:` annotation: the first degrades to a wget → python3 → `echo unknown` probe ladder whose printed word `wsl_phases.ps1` parses, and the second omits alpine/arch from its detection because neither `rpm -ql` nor `dpkg-query -L` applies there — the venv fallback below covers them.
- `nx upgrade` no longer prints `evaluation warning: stdenv.isDarwin is deprecated, use stdenv.hostPlatform.isDarwin instead`. `nix/scopes/base.nix` and `nix/scopes/docker.nix` now use `stdenv.hostPlatform.isDarwin`.
- **Root-scope installers no longer succeed silently on an unsupported distro.** `install_podman.sh`, `install_zsh.sh` and `install_docker.sh` had a `case $SYS_ID` that either lacked a `*)` arm or had one that printed a yellow notice and exited 0, so on any distro outside the supported six they printed "installing …", installed nothing, and returned success. `linux_setup.sh` read that as done and carried on — layering distrobox onto a box with no container runtime, or rendering a zsh profile for a shell that was never installed (`nix/scopes/zsh.nix` ships plugins, not the zsh binary). `install_distrobox.sh` was worse: its detection case left `installed` unassigned and `set -u` killed the script with a bare `installed: unbound variable`. All four now end in a `*)` arm that exits non-zero and names the script, the distro's actual `ID` from `/etc/os-release` and the supported set — `linux_setup.sh` has no `ERR` trap and its `EXIT` trap prints nothing to the console, so that message is the only diagnosis the user gets. `install_base.sh`'s `*)` arm is deliberately left as a soft skip, and `install_docker.sh`'s `alpine) exit 0` stays (docker-ce has no Alpine path). Paired with this, `linux_setup.sh` now tolerates a failure of the *optional* root-scope scopes (upgrade, distrobox, docker, zsh) with a yellow warning instead of aborting: the installers fail loudly so the failure is diagnosable, but a single optional scope must not cost the user the whole provision. This matters because `check_distro.sh` auto-emits the `zsh` scope from nothing more than `/usr/bin/zsh` existing, so an unsupported distro would otherwise abort before `nix/setup.sh` and lose the distro-agnostic environment it would otherwise get. `install_base.sh` and `install_nix.sh` are mandatory and stay fatal, and the podman/distrobox pair is chained so a failed runtime install still prevents distrobox being layered on top of it. A tolerated failure is not silent: the failed step names are collected, `install.json` records `status: "partial"` with them in the `error` field instead of a bare `success`, and the list is re-printed at the very end of the run — the individual warning fires before `nix/setup.sh` floods the terminal, so it would otherwise have scrolled away. `nx doctor` warns on the new status and `nx version` shows it in red, so a run that skipped docker after a network blip no longer reports a clean install.
- **`upgrade_system.sh` silently skipped the upgrade on Alpine.** Its distro-detection `sed` was the only one in the repo missing `alpine` from the alternation, so `SYS_ID` was always empty there and the `alpine)` arm was dead code — `linux_setup.sh --sys_upgrade true` and the WSL phase both reported success having upgraded nothing. Restored the canonical six-distro pattern and added the non-zero `*)` arm (both together: the arm alone would have turned Alpine's silent skip into an abort). The `arch)` arm also read `$WSL_DISTRO_NAME` bare under `set -eu`; since `sudo` scrubs that variable even on ArchWSL, the script aborted with "parameter not set" before any upgrade ran, and the ArchWSL fakeroot fix it guards never executed. Now `${WSL_DISTRO_NAME:-}`.
- **Docker group membership is no longer gated on systemd.** `enable_docker_service && add_docker_user "$user" && exit 0 || exit 1` chained the `usermod` behind service startup, and `enable_docker_service` returns non-zero whenever systemd is absent — exactly the container/Coder/CI-runner environments `install_nix.sh` explicitly probes for. The user never got added to the docker group, the script exited 1, and `linux_setup.sh` (unguarded, `set -e`) died before reaching `nix/setup.sh`. The already-installed branch had the identical short-circuit, so every rerun failed at the same point with only `::warning:: systemd is not running`. The group add now runs first and a missing systemd is a warning, not a failure; a genuine service-start failure is still fatal.
- **`install_distrobox.sh` no longer adds an Ubuntu-only PPA on Debian.** The shared `debian | ubuntu` arm ran `add-apt-repository -y ppa:michel-slm/distrobox` unconditionally. Launchpad PPAs publish no Debian suites, so on Debian this wrote a source pointing at `.../ubuntu` stamped with the Debian codename — a 404 that aborted the install mid-run and left a broken source file failing every later `apt-get update` on the box. `add-apt-repository` also ships in `software-properties-common`, which `install_base.sh` does not install, so on a minimal image the command was missing outright. The arm now prefers the distro package (Debian 12+, Ubuntu 23.04+) and falls back to the PPA only on Ubuntu and only when `add-apt-repository` exists, removing the added source again if the install fails.
- **`linux_setup.sh` died on any host without `jq`.** It sourced `.assets/lib/scopes.sh`, which hard-`exit 1`s when `jq` is missing — and because the library is *sourced*, that exit killed the orchestrator itself, after `install_base.sh` and `install_nix.sh` had already mutated the system and with every rerun failing at the same line. `jq` is an always-nix package that `install_base.sh` deliberately does not provide, so it only arrived via `phase_bootstrap_install_jq` inside `nix/setup.sh` — 60 lines further on than the script could reach. The defect was ordering, not packaging: `nix/setup.sh` runs that bootstrap phase *before* its own `source scopes.sh`, and `linux_setup.sh` performed the same two steps while skipping the bootstrap between them. It now runs the same phases (guarded on `jq` actually being absent, so the common path is untouched), sourcing the nix profile first since `install_nix.sh` does not put `nix` on the calling shell's `PATH`, and running the same cert phase as `nix/setup.sh` so a stale `NIX_SSL_CERT_FILE` cannot break the bootstrap fetch.
- **TLS verification is no longer disabled on downloads.** `download_file` in `.assets/lib/helpers.sh` carried `-k` (`--insecure`) inside its bundled `-#Lko` flag group, so peer and host verification were off for every caller — including `install_gh.sh`, which installs the downloaded bytes into `/etc/apt/keyrings` as root and names them `signed-by=` in the github-cli apt source, making an unverified download apt's package-signing trust anchor. The same helper fetches the gcloud SDK tarball (extracted, its bundled `install.sh` executed) and the miniforge installer (piped to `bash`). The flag traced back to the original fork import with no commit message, comment or design note justifying it, and it bypassed the CA-bundle machinery that exists precisely for the corporate-MITM case. Dropped, with `--proto '=https' --proto-redir '=https' --tlsv1.2` added. `-f` was deliberately *not* added: the retry/404 handling reads `%{http_code}` and needs curl to exit 0 on an HTTP error. The same TLS guard was added to the two Docker keyring fetches in `install_docker.sh`, the `gh.io` Copilot installer in `install_copilot.sh`, and the single-user nix installer fetch in `install_nix.sh`, which was the third call site contradicting the "both call sites enforce TLS 1.2+" claim in `docs/decisions.md` (now corrected to three). Both of those last two resolve through a redirect — `gh.io` is a shortener and `nixos.org/nix/install` answers `302` to `releases.nixos.org` — but `--proto '=https'` alone already constrains those hops, since curl does not let `--proto-redir` re-permit a protocol `--proto` denied. `--proto-redir` is included as explicit belt-and-braces rather than as the guard, so `--proto` must not be dropped in favour of it.
- **A failing Copilot CLI self-update no longer aborts the rest of user setup.** On every re-run `install_copilot.sh` made an unguarded `copilot update` network call under `set -euo pipefail`, and `setup_common.sh` invokes that script as its very first action with no guard and under its own `set -euo pipefail`. A transient updater failure (offline, GitHub outage, expired auth) therefore killed the zsh plugin setup, PowerShell module install and user-profile rendering that follow — and the caller only surfaced a generic "common post-install setup completed with errors", so the user had no way to tell which steps were skipped. Refreshing an already-installed optional tool is now a warning; the first-time install branch stays fatal.
- **Legacy Docker package removal no longer hangs the unattended path.** The `dnf remove` and both `apt-get remove` calls that clear pre-existing `docker`/`docker.io` packages ran without `-y`, so the "Is this ok [y/N]" prompt read EOF under `sudo`/`Invoke-WslExe`, the package manager aborted non-zero, and `set -euo pipefail` killed the script before `docker-ce` was installed — old packages left in place, new ones never arriving. (`DEBIAN_FRONTEND=noninteractive` only affects debconf, not apt-get's own confirmation.) Added `-y` to all three and dropped the `2>/dev/null` that was hiding the reason for the failure.
- **`install_nix.sh --no-daemon` no longer leaves `~/.config` owned by root.** Running as root, `mkdir -p "$(dirname "$nix_conf")"` also created `$user_home/.config` when absent — the normal case for a freshly created user in the Coder/container scenario the flag targets — while the follow-up `chown -R` covered only the `.config/nix` leaf. Every later user-scope write under `~/.config` (`dev-env`, `certs`, `shell`) then failed with permission denied, on the one path where nothing runs as root afterwards to repair it. The whole created chain is now chowned back to the invoking user, and the user's primary group is resolved so the `chown` calls here and on `/nix` no longer leave the group as `root`.
- **`.assets/scripts/linux_setup.sh` could not accept the hyphenated `--omp-theme` spelling.** It derives a variable name from each flag and assigns it with `declare`, which rejects a hyphen, while `nix/setup.sh` spells the same flag with one. Users moving between the two entry points hit it. Flag names are now normalized to underscores, so either spelling works in either script.
- **`nix/uninstall.sh` left shell caches pointing into the store it had just deleted.** `~/.cache/oh-my-posh/init.*` and the PowerShell `ModuleAnalysisCache-*` / `StartupProfileData-*` files embed absolute `/nix/store` paths. `_nx_clear_stale_caches` already sweeps them after an upgrade for exactly that reason, but the uninstaller never did. Phase 1 now removes them, leaving unrelated files under `~/.cache/powershell/` alone.

## [1.18.4] - 2026-08-19

### Fixed

- `wsl/wsl_install.ps1`'s `-FixNetwork` switch is now forwarded to the delegated `wsl_setup.ps1` call. Previously the parameter was accepted and documented but never appended to the built command string, so passing `-FixNetwork` silently had no effect.

## [1.18.3] - 2026-08-18

### Fixed

- PowerShell module install no longer stalls on an interactive "Untrusted repository" prompt during unattended provisioning: `module_manage.ps1`'s `Install-PSResource` fallback for required modules not vendored under `modules/` (e.g. do-az's `Az.Accounts` deps) hit PSGallery before it was trusted. The fallback now passes `-TrustRepository`.

## [1.18.2] - 2026-07-31

### Fixed

- Shell-init no longer errors on Coder workspace boot: the nix-profile dot-source line rendered into `.bashrc`/`.zshrc` by `_nx_render_nix_block` (`.assets/lib/nx_profile.sh`) now carries a runtime `[ -f ... ] &&` guard, matching its sibling source lines. Previously the existence check happened only at render time, so an early login shell sourced during workspace bring-up (before `entrypoint.sh` reinstalls the nix profile) hit a "No such file" error. pwsh is unaffected — its `nix:path` region builds PATH directly and never dot-sources `profile.d/nix.sh`.
- Install/configure status labels are now attributed in setup logs. Scripts routed through `_io_run` (which captures stderr and only replays it on failure) were printing their "installing"/"updating"/"already installed" announcements to stderr, so on the normal success path the labels were swallowed while the tools' own stdout chatter (e.g. Copilot's "Checking for updates...") appeared unattributed. Moved those human-facing labels to stdout in `install_copilot.sh`, `install_gcloud.sh`, and `nix/configure/terraform.sh` (matching the `install_docker.sh` convention). Genuine error lines stay on stderr, where `_io_run` correctly surfaces them on failure.
- `nx install`/`nx remove` are now transactional: `packages.nix` is rolled back if the subsequent `nix profile upgrade` fails or is interrupted (Ctrl-C). Previously the manifest was committed to disk before the slow apply, so a cancelled or failing build left `packages.nix` listing a package the profile never received — and because `flake.nix` rebuilds the whole environment from `packages.nix`, a name-valid-but-unbuildable package would then make every later `nx upgrade` and `nix/setup.sh` run fail until the name was removed by hand. A signal/failure now restores the prior manifest so declared state stays in sync with the profile.

## [1.18.1] - 2026-07-29

### Changed

- Deduplicated internal shell helpers (no behavior change): the invoking-shell detection ladder in `nx_doctor.sh` (`_detect_invoking_shell`), the `pip show` → certifi-path parse repeated 3× in `functions.sh` `fixcertpy` (`_certifi_from_show`), and the two identical PEM-bundle serial-extraction loops in `certs.sh` (`_cert_bundle_serials`).

### Removed

- Dead-code cleanup: removed unreferenced files (benchmark toys `cmd_bench.ps1`/`cmd_bench_compare.ps1`/`term_bench.{ps1,sh}`, orphaned `set_ulimits.sh`/`set_authorized_keys.sh`/`enforce_ssh_git_protocol.sh`, and the superseded legacy PowerShell config `profile.ps1`/`_aliases_linux.ps1`/`_aliases_common.ps1`, fully absorbed into `profile_nix.ps1`/`_aliases_nix.ps1`), the unused `_with_timeout` helper in `.assets/lib/helpers.sh` (zero callers; `nx_doctor` uses `_dr_timeout_cmd`), and a dead `sh.in` glob token in `.editorconfig`.
- Consolidated the duplicated managed-env-block renderer: the legacy zsh-setup copy `.assets/lib/env_block.sh` is removed and `setup_profile_user.zsh` now sources `nx_profile.sh` directly, leaving a single `_nx_render_env_block` definition instead of two hand-synced copies (rendered output byte-identical).

## [1.18.0] - 2026-07-29

Aligns macOS with its native BSD userland (no more GNU coreutils shadowing system tools), makes GitHub SSH-key registration opt-in, and fixes two latent macOS issues surfaced along the way. Also consolidates release tooling on `/release-auto` and retires `/prepare-release`.

### Added

- `--register-ssh-key` (and `NX_REGISTER_SSH_KEY=1`) opt into registering the generated SSH key with GitHub. Registration is otherwise skipped, so a pre-existing narrow-scope token no longer triggers a device-code prompt mid-install.
- `/release-auto --reopen` re-cuts an already-cut-and-pushed release with no new changes, folding review-coda follow-up commits into clean per-group commits; it skips the version bump and `make upgrade` so the release payload stays frozen.
- `make mkdocs-build` builds the docs with `mkdocs build --strict`, catching broken links and other strict-mode failures before they ship.

### Changed

- On macOS the always-installed base no longer includes GNU `coreutils`, `findutils`, or `gawk`. These reimplement macOS's BSD userland with different flags/output and, because `~/.nix-profile/bin` is prepended to `PATH`, silently shadowed the system tools every macOS script relies on. Linux/containers still get them; macOS users who want GNU tools opt in with `nx install coreutils findutils gawk`. See [decision 0009](design/decisions/0009-macos-bsd-userland.md).
- GitHub SSH-key registration during setup is now opt-in (previously automatic). The local `~/.ssh/id_ed25519` key is still generated and `known_hosts` is still populated.

### Fixed

- `nix/configure/gh.sh` no longer launches an interactive `gh auth refresh` device-code flow under `--unattended` or without a TTY, which could hang automated/CI installs when the existing token lacked the `admin:public_key` scope.
- `nix/configure/omp.sh` resolves the oh-my-posh store path without GNU-only `readlink -f`, which would otherwise break on macOS once GNU coreutils is no longer installed.

### Removed

- The `/prepare-release` skill, superseded by `/release-auto`. Its shared leaf scripts (`extract.py`, `cspell_words.py`, `test_stats.py`, `extract_signals.py`) moved to `.claude/skills/release-auto/scripts/`.

## [1.17.0] - 2026-07-28

Adds `ktog`, a cross-shell toggle for the kubernetes prompt segment, hardens CI by pinning the third-party Nix installer action to an immutable commit SHA, and hardens the PowerShell `kubectl` version manager (checksum-verified atomic downloads plus correct `~/.local/bin` PATH precedence).

### Added

- `ktog` toggles the kubernetes context segment in the oh-my-posh prompt on/off for the current shell session, applying on the next prompt render (no per-keystroke redraw). Available in bash/zsh (`aliases_kubectl.sh`) and PowerShell (`_aliases_nix.ps1`); guarded on oh-my-posh being the active prompt. Kept repo-scoped rather than in the vendored `aliases-kubectl` module, which `nx update` overwrites from upstream `ps-modules`.
- The four `omp_cfg/*.omp.json` themes now give the `kubectl` segment the `k8s` alias that `ktog` targets. `ktog` wraps `oh-my-posh toggle`, which has no starship equivalent, so it is intentionally oh-my-posh-scoped.

### Changed

- CI workflows pin `DeterminateSystems/nix-installer-action` to an immutable commit SHA (`v22`) instead of the mutable `@main` tag, closing a supply-chain gap where a compromised upstream `main` could run in CI.
- Bumped the pinned `markdownlint-cli2` pre-commit hook to `v0.23.2`.
- `Set-KubectlLocal` now downloads the server-matched `kubectl` via the new `Invoke-KubectlDownload`, which verifies the binary against the official SHA256 checksum, streams to a temp file with progress and a request timeout, and moves it into place atomically. A stalled, interrupted, or corrupted download can no longer hang the terminal or replace a good binary with a partial one.

### Fixed

- `/release-auto` `abort` now rewinds release commits only when its safety backup ref is an ancestor of HEAD, so aborting against an orphaned backup from a divergent or already-shipped cycle no longer resets the branch onto foreign history. `start` also refuses when leftover `.release/` state is from an already-tagged version, pointing at `abort` to clear it safely.
- `/release-auto` coda `recut` now gates only when the commit-plan genuinely cannot execute (an unclaimed orphan path or a group whose globs match nothing), instead of on any covered-set delta. Reverting a change mid-coda, or adding a file the plan already claims, no longer dead-ends the reconcile gate; the set-delta is reported as advisory context and `confirmed_covered_set` is re-seeded after each recut.
- PowerShell now keeps `~/.local/bin` ahead of `~/.nix-profile/bin` on `$PATH`, matching bash/zsh. The nix-managed profile's `nix:path` region re-fronts `~/.local/bin` after prepending the nix profile dirs, so user-managed shims (e.g. the `kubectl` version symlink from `Set-KubectlLocal`) shadow the nix package instead of losing to the latest nix `kubectl`. bash/zsh already got this ordering for free from the login shell pre-populating `~/.nix-profile/bin`; PowerShell has no login hook, so the ordering was inverted. Takes effect on the next `nx profile regenerate`.

## [1.16.1] - 2026-07-24

### Fixed

- `nix flake update` no longer hits the unauthenticated GitHub API rate limit (60 req/h) during `nx update`. The flake update phase now passes a GitHub token to `nix` via the `NIX_CONFIG` env var (keeping the secret off the command line), sourcing it from `GITHUB_TOKEN` (CI/headless) or `gh auth token` (interactive sessions). Falls back silently to unauthenticated if neither is available.
- `codify_learnings` now captures multi-line `Codified-Learning:` trailers in full, joining continuation lines into one paragraph until a blank line, the next trailer, or end of message. Previously only the first line survived, silently truncating codified lessons.
- `run_bats` now strips inherited `GIT_*` env vars before spawning bats, so tests that create temp git repos no longer inherit `make lint`'s scratch `GIT_INDEX_FILE` and corrupt their commits.
- `/release-auto` wipes its whole `.release/` state dir on finish (previously left `decision.json` behind), refuses `push` when a plan-covered fix was edited but not re-cut, refuses `start` when the version is already cut and pushed (nothing to do), and no longer lets `abort` unwind an already-finalized, pushed release.
- `/release-auto` review coda now runs the heterogeneous-model `/second-opinion` pass (Step 4a) before the Copilot PR review, restoring the two-layer review its design specified; `--skip-review` skips both.

## [1.16.0] - 2026-07-24

Adds `/release-auto`, an orchestrator-driven successor to `/prepare-release` that inverts control: a stateful Python driver runs the deterministic release spine headless and calls the agent only at a few batched decision gates, cutting the token cost of a release.

### Added

- `/release-auto` skill: `release.py` orchestrator drives the release spine (`make lint`, extract, `make upgrade`, version bump, commit-plan recut, `lint-diff`, force-push, PR upsert) headless and stops at batched gates (`DECISION_NEEDED`, exit 10) where the agent supplies CHANGELOG prose, cspell classification, commit topology, and review triage.
- Commit topology as data: an agent-authored `commit-plan.json` (glob→commit, file-granularity) that `release.py recut` executes and re-executes, so re-cutting after a review fix is a scripted verb with zero agent turns. `recut` pre-validates the whole plan before touching git and runs `lint-diff` inside the same atomic block; any failure soft-rewinds the commits and leaves all release work in the working tree, so a failed cut never loses uncommitted work or strands git mid-rewrite.
- `reconcile` set-diff that gates only on a covered-set delta (new/orphan/newly-touched path); pure content re-edits of already-approved files recut silently. Committed `review-policy.json` default proposes a disposition for every fresh PR-review thread (known false positives, path-ownership, accepted-intentional) for one-bundle confirmation.
- `pytest` dev dependency and a `tests/skills/` suite for skill-script pure functions, wired into `make test-unit` alongside bats and Pester.

## [1.15.0] - 2026-07-24

Restores Azure/Graph interactive PowerShell login on headless Linux behind Conditional Access policies that block device-code auth, ported from upstream `linux-setup-scripts`. Also fixes a first-provision make-completer gap and hardens the release tooling.

### Added

- MSAL browser auth for headless Linux. A `wslview` shim (`.assets/config/bin/wslview`) is installed to `~/.local/bin` by `setup_profile_user.ps1` on headless Linux only (Linux AND no real MSAL opener such as `xdg-open`/`microsoft-edge` AND no genuine `wslview` on PATH). MSAL.NET execs `wslview <auth-url>` as its last-resort browser opener; the shim prints the sign-in URL for CTRL+Click and keeps MSAL's localhost redirect listener alive, so `Connect-AzAccount` / `Connect-MgGraph` use the browser auth-code flow instead of device code (blocked by Entra Conditional Access). Desktop Linux with a real opener is left untouched.
- `-NoVerify` switch across the `aliases-git` commit/push functions (module synced to `1.24.0`), appending `--no-verify` to skip pre-commit/pre-push hooks.

### Changed

- `prepare-release`'s `extract.py` now reports the full release footprint when a branch is cut with uncommitted work: `DIFF_STAT` diffs the last tag against the working tree (committed + staged + unstaged) and a new `UNCOMMITTED` chunk surfaces untracked files. On a clean tree the output is unchanged.
- Bumped pinned pre-commit hooks (`ruff` `v0.16.0`) and refreshed transitive dependencies (`certifi`, `platformdirs`, `soupsieve`) in `uv.lock`.

### Fixed

- Make completer was never registered on a first `pwsh`-scope provision. `.assets/setup/setup_common.sh` ran `setup_profile_user.ps1` before copying the user-scope PowerShell modules, so the make-completer block (gated on `Register-MakeCompleter` from `do-unix`) found no module on disk and was silently skipped - it only appeared on a re-provision. Reordered the pwsh block to install modules first, then run the profile setup, then install Az (unchanged position, after PSGallery is trusted).
- `Connect-AzAccount` interactive login on Linux now disables the WAM broker. `.assets/setup/setup_common.sh` runs `Set-AzConfig -EnableLoginByWam 0` (idempotent) after the Az modules install under the `az` scope; the WAM broker (`msalruntime.so`) is non-functional on all Linux, so interactive login must fall through to the browser auth-code flow.
- `.assets/setup/setup_gh_repos.sh` no longer re-runs `git clone` on already-present repos each rerun, and its summary distinguishes a genuine clone failure (network/DNS) from "already cloned" - it only clones when the target directory is absent and tracks `cloned`/`failed` separately.

## [1.14.0] - 2026-07-20

### Added

- `gremlins` hook now gives markup files (`.md`, `.html`, `.htm`) a curated allow-list for intentional typography (em dash, no-break space), while still flagging smart quotes, en dash, and invisible characters everywhere.
- `align_tables` hook preserves literal pipes inside Obsidian wikilinks (`[[target|display]]`) and `\|` escapes so table cells containing them are no longer split mid-column.
- `do-common` PowerShell module synced to `2.0.0`: adds `Split-UriHostPort` and refactored certificate/python helpers. `Get-Certificate`'s `-BuildChain` switch is renamed `-PresentedChain`; the `wsl_certs_add.ps1` caller is updated to match.

### Changed

- Bumped pinned pre-commit hooks (`ruff` `v0.15.22`, `markdownlint-cli2` `v0.23.1`, `cspell-cli` `v10.0.1`) and refreshed transitive dependencies in `uv.lock`.
- `make lint` / `lint-diff` now run hooks against a disposable scratch index (`GIT_INDEX_FILE`) instead of staging the whole tree and restoring, so the user's staged state is never touched.
- CI `repo_checks` workflow runs on `ubuntu-slim` and installs Pester `6.0.0`.

### Fixed

- `align_tables` no longer breaks alignment on narrow columns; separator cells now honor the GFM one-dash minimum instead of an arbitrary three-dash floor that broke MD060 pipe alignment.
- `modules_update.ps1` no longer fails on macOS - the `sed -i` call (which BSD sed rejects) is replaced with a native .NET `[IO.File]` read/replace/write.

## [1.13.0] - 2026-06-14

Cross-platform docker support reaches first-class on macOS: `--docker` now installs colima plus the docker CLI trio via nix, and the configure hook auto-mirrors host-trusted CA certs into the Lima VM so corporate-MITM environments work out of the box. A new lint-time hook closes a long-standing trap where common `mv -i` / `cp -i` aliases silently hung `nx install`.

### Added

- macOS `--docker` scope installs a Docker Desktop-free stack via nix: `colima`, `docker-client`, `docker-compose`, `docker-buildx`. Linux `--docker` unchanged (still root-installed `docker-ce`). `nx doctor` skips bin auditing for the docker scope on both platforms (`# bins: (external-installer)`) since binary locations vary by install path.
- `nix/configure/docker.sh` upserts an `envy-nx:certs` managed block into the colima template and each `~/.colima/<profile>/colima.yaml` - mounts `~/.config/certs` into the Lima VM and trusts `ca-custom.crt` on every boot, extending host-side cert handling (§3g) across the VM boundary.
- `check-no-aliased-builtins` pre-commit hook forbids bare `mv` / `cp` in interactively-sourced shell files (the source of the `nx install` hang). Suppress with `# alias-ok` for the rare exception.
- `tests/hooks/_file_scopes.py` centralizes the interactively-sourced-files list as the single source of truth for shell-rule hook scopes. `check_zsh_compat` / `check_bash32` migration queued as CQ-003.

### Changed

- Refreshed test / hook counters in `docs/standards.md`, `docs/index.md`, `docs/architecture.md`, and `docs/decisions.md` to match the current 27 bats / 9 Pester totals after this release's new tests.

### Fixed

- `nx install` / `nx scope add` no longer hang under `alias mv='mv -i'` or `cp -i`. Bare `mv`/`cp` calls in `nx.sh`, `nx_scope.sh`, `helpers.sh`, `profile_block.sh`, `nx_doctor.sh`, and `certs.sh` now use `command` to bypass aliases and shell-function shadows.

## [1.12.0] - 2026-06-13

### Added

- `setup_vscode_macos_env` in `.assets/lib/vscode.sh` configures VS Code desktop on macOS: writes `~/.nix-profile/bin` to `/etc/paths.d/nix` for GUI-app PATH resolution and registers nix-managed `pwsh` in VS Code User settings.
- `.shellcheckrc` at the repo root centralizes ShellCheck global excludes, shared by pre-commit, VS Code, and CLI invocations.
- Post-install cleanup of the legacy `do-linux` PS module during `setup_common.sh` module installation phase.
- `design/cleanup_queue.md` consolidates deferred tech-debt removals with a `CQ-NNN` template and `# CLEANUP:` code annotations for grep-ability.

### Changed

- **PowerShell module rename**: `do-linux` → `do-unix`. All references updated in `setup_common.sh`, `setup_profile_user.ps1`, `module_manage.ps1`, and `modules_update.ps1`.
- ShellCheck `--exclude=` args moved from `.pre-commit-config.yaml` to `.shellcheckrc`; `--severity=warning` remains in pre-commit args (`.shellcheckrc` does not support `severity=`).
- `setup_vscode_server_env` jq invocation hardened with error guard to avoid leaving a truncated `.tmp` file on parse failure.
- `design/marker_rename_cleanup.md` renamed to `design/cleanup_queue.md` and restructured as a multi-item cleanup ledger.

### Fixed

- `nx doctor` bats tests now pin `SHELL=/bin/bash` in `setup()`, fixing 9 test failures on macOS where `$SHELL` defaults to `/bin/zsh` and the doctor audited `.zshrc` instead of `.bashrc`.
- `Sync-WslSshKeys` Pester test now pins `$HOME` to a Windows-like path and derives the expected WSL mount path using `$HOME` (matching the function's v1.11.5 change), fixing a failure on macOS where `$HOME` produced an invalid `/mnt/` path.
- Pester parallel runner now reports failed test names and error messages instead of just the count.
- PowerShell profile adds `/usr/local/bin` to PATH on macOS; bash/zsh get it from `path_helper` but pwsh has no equivalent hook, so `code` and other Homebrew-installed tools were invisible.

## [1.11.5] - 2026-06-09

### Added

- `fix_wsl_dns.sh` script for Debian/Ubuntu WSL2 distros that fixes flaky DNS resolution caused by a boot-order race between `systemd-resolved` and the WSL2 kernel DNS proxy on port 53.

### Changed

- `/prepare-release` Phase 1 step 6 now runs `make upgrade` instead of `uv lock --upgrade`, which also aligns `.pre-commit-config.yaml` `rev:` pins via `prek autoupdate` automatically.

### Fixed

- `Resolve-WslGtkThemePreference` now uses parameter splatting and a proper try/catch instead of backtick line continuation with `-ErrorAction SilentlyContinue`; defaults to light theme when the registry key is missing.
- `Sync-WslSshKeys` derives the WSL `/mnt` path from `$HOME` instead of `$env:HOMEDRIVE`/`$env:HOMEPATH`, which can be unset by Group Policy.

## [1.11.4] - 2026-05-31

### Added

- `extract_signals.py` in `/prepare-release` scripts for learning-signal extraction and ARCHITECTURE.md staleness detection.

### Changed

- `nx install` and `nx scope add` now batch-validate all package names in a single `nix eval` against the locked nixpkgs rev from `flake.lock`, cutting cold-cache validation from minutes to seconds.
- Extracted `_nx_all_scopes` and `_nx_write_config` helpers from `_nx_scope_dispatch`, removing duplicated orphan-scope discovery and `config.nix` rewrite logic.
- `check-bash32` pre-commit hook now covers all `nx` family files (`nx.sh`, `nx_pkg.sh`, `nx_scope.sh`, `nx_profile.sh`, `nx_lifecycle.sh`) since they run under macOS bash 3.2 via lazy-load from `aliases_nix.sh`.
- `/prepare-release` skill gains Phase 3.6 (extract learnings from WIP history), Phase 3.7 (ARCHITECTURE.md staleness check), verification rerun in Phase 3.5, clean-branch skip heuristic, and user-approval gate before history rewrite.
- Migrated `pyproject.toml` from `[project.optional-dependencies]` extras to `[dependency-groups]`; `Makefile` lint targets now use the `PREK_RUN` macro that preserves prior staging across hook runs.
- Unpinned `uv` version in CI workflows (`docs-gh-pages.yml`, `repo_checks.yml`) to track latest stable.
- Bumped `prek` 0.4.1 to 0.4.3, `ruff` 0.15.14 to 0.15.15, and transitive deps.

## [1.11.3] - 2026-05-24

### Changed

- `/address-pr-review` and `/second-opinion` skills generalized into standalone, repo-agnostic skills; removed `/prepare-release`-specific coupling so they work from any caller or standalone invocation.
- `/second-opinion` now includes Phase 0 (`review_brief.py check`/`discover`) to auto-detect repo mismatch in `REVIEW-BRIEF.md` and offer a one-time rewrite when ported to a new project.
- `/prepare-release` Phase 3.5 now uses a challenge-first protocol for `/second-opinion` findings: each finding is validated against the author's intent before acting, with a transparent summary of verdicts (`fixed`/`dismissed`/`needs-user-judgment`).

## [1.11.2] - 2026-05-24

### Added

- `/review` helper scripts (`review_status.py`, `review_prepare.py`, `review_next.py`, `review_triage.py`) replacing manual JSON parsing with deterministic Python; `review_status.py` outputs a box-drawn table with bold ANSI header.
- Automatic worktree merge and cleanup after `/review act` and `/review fix` cycles; the user no longer manages worktree artifacts.

### Changed

- `/prepare-release` Phase 3.5 now runs `command -v copilot` explicitly instead of assuming unavailability; Phase 5.5 clarified as independent of Copilot CLI (uses server-side GitHub Copilot reviewer via `gh`).
- Review subagents (reviewer, fixer, verifier) now avoid `cd &&` compound commands and `find -exec` to reduce permission prompts under `acceptEdits` mode.

## [1.11.1] - 2026-05-24

### Changed

- Completed Reads:/Writes: phase-boundary headers across all orchestration files (`nix_profile.sh`, `bootstrap.sh`, `scopes.sh`, `configure.sh`, `profiles.sh`, `post_install.sh`, `platform.sh`); added explicit `# Writes: (none)` where phases have no variable outputs.
- Extracted `_io_install_nix()` shim in `io.sh` wrapping the full `curl | sh` nix installer pipeline so tests can override the entire invocation.
- Wrapped bare `mkdir`/`ln` calls in `configure.sh` pwsh symlink setup with `_io_run` for test interception.
- Moved `SECONDS=0` from `phase_nix_profile_update_flake` into `phase_nix_profile_apply` so elapsed-time reporting is self-contained.
- Replaced silent `|| true` on nix GC commands in `post_install.sh` with visible `warn` messages so failures are reported without aborting setup.
- Documented `_io_run` exception for interactive scripts (`gh.sh`/`git.sh`) and hook sourcing contract in phase headers.

## [1.11.0] - 2026-05-23

Adds a tool-agnostic L4 compounding-engineering layer plus L7 author-time and gate-time review skills. `AGENTS.md` becomes the shared context surface for any AI coding agent, exposing three lazy-loadable layers via a "Compound knowledge" table: `ARCHITECTURE.md` (how things connect), `design/decisions/` (8 seed ADRs), and `design/lessons.md` (auto-populated via commit trailers). New skills: `/second-opinion` invokes Copilot CLI pre-push; `/address-pr-review` drives state-aware response to Copilot's PR-review threads post-push.

### Added

- Promoted `AGENTS.md` to a real file at repo root (was a symlink to `.claude/CLAUDE.md`); `.claude/CLAUDE.md` now symlinks to it. Trimmed from 182 to 76 lines; bash/PowerShell style moved to glob-scoped `.claude/rules/` files.
- `design/decisions/` with 8 seed ADRs distilled from `docs/decisions.md` (bash 3.2, three tiers, managed blocks, phase orchestration, JSON schema, Nix not Homebrew, bash not Python, unfree opt-in) plus `INDEX.md` scope index for agent lazy-loading.
- `design/lessons.md` operational-lessons ledger with seed entry (L-000) and two back-promoted learnings: L-001 (render-time heuristics) and L-002 (cache-staleness after Nix GC). Auto-populated by `Codified-Learning:` commit trailers via the post-merge workflow.
- `.github/workflows/codify_learnings.yml` + `tests/hooks/codify_learnings.py` - post-merge auto-codification. Scrapes trailers from merged PRs, appends `L-NNN` entries to `design/lessons.md`, opens auto-merging follow-up PRs. Self-recursion guard skips the workflow's own PRs.
- `tests/hooks/check_learning_trailer.py` - commit-msg hook nudging for `Codified-Learning:` trailers on high-leverage paths. Skippable via `# no-learning`.
- `.claude/rules/bash-style.md` and `.claude/rules/powershell-style.md` - glob-scoped Claude Code rules loaded only when editing matching file types. PowerShell rule covers parameters, error handling, strings, collections, WSL patterns, and module imports extracted from `wsl/` and `modules/` scripts.
- `.github/PULL_REQUEST_TEMPLATE.md` - Summary / Test plan / Codified learnings / Linked work sections.
- New `ARCHITECTURE.md` §6.9 recipe ("Codify a learning"), new `CONTRIBUTING.md` § "Codifying learnings", and `docs/standards.md` subsection cross-linking `design/lessons.md`.
- `/second-opinion` skill invokes GitHub Copilot CLI (`gpt-5.3-codex` by default) for a heterogeneous-model author-time review of the current branch's changes since `git merge-base main HEAD`; reads a curated `.claude/skills/second-opinion/REVIEW-BRIEF.md` for focused project context (cross-shell parity, bash 3.2 compat, do-not-flag list).
- `/prepare-release` Phase 3.5 invokes `/second-opinion` before the destructive soft-reset so review-driven fixes get absorbed into the WIP commit history and Phase 4's per-prefix consolidation cleans them up for free. Skippable via `--skip-review`; non-blocking if `copilot` is unavailable.
- `/address-pr-review` skill - state-aware Copilot PR-review handler. Detects fresh vs stale reviews by SHA comparison, triggers Copilot via `gh pr edit --add-reviewer` when needed, polls until completion, classifies fresh unresolved threads (fix/resolve-only/skip), and resolves silently via GraphQL. State + freshness logic lives in `pr_review.py` for independent testing.
- `/prepare-release` Phase 5.5 invokes `/address-pr-review` after push to drive the review to a clean state; 2-iteration cap; `--skip-review` now covers both Phase 3.5 and Phase 5.5.

### Changed

- `AGENTS.md` now opens with a "Compound knowledge" table exposing all three lazy-loadable layers equally. Style sections replaced by `.claude/rules/` files; OpenWolf section removed (redundant with root `CLAUDE.md`).
- `grill-with-docs` skill rewritten: targets `design/decisions/` instead of `docs/adr/`; ADR format adds `**Constraint:**` and `**Scope:**` fields; CONTEXT-FORMAT.md removed (DDD concept, not applicable). Documents both capture paths (direct write during grilling, `Codified-Decision:` trailer on merge).
- Refreshed test-case and hook counters in `docs/standards.md`, `docs/index.md`, `docs/decisions.md`, and `docs/architecture.md` to match live totals (658 cases / 25 hooks / 13 custom).

## [1.10.6] - 2026-05-22

### Changed

- `nix/setup.sh --unattended` now runs `gcloud components update --quiet` when gcloud is already installed, keeping the CLI current in MDM/Ansible/CI flows. Interactive re-runs still skip with the existing hint message.
- Refreshed test-case counters in `docs/standards.md` and `docs/decisions.md` to match the live count (495 bats + 142 Pester = 637 cases) after the new oh-my-posh init-cache regression tests shipped with the fix below.

### Fixed

- `nx upgrade`, `nx gc`, and `nix/setup.sh`'s post-install GC phase now sweep stale `~/.cache/oh-my-posh/init.*.sh` (bash) and `init.*.ps1` (pwsh) files in addition to the existing `~/.cache/powershell/{ModuleAnalysisCache,StartupProfileData}-*` sweep. Without it, bash and pwsh prompts errored with `bash: /nix/store/<old-hash>-oh-my-posh-<ver>/bin/oh-my-posh: No such file or directory` at every render after `nix store gc` deleted the previously-cached binary's store path. oh-my-posh keys its init cache on `(config, shell)` only - NOT binary version - so the cached one-liner the bash/pwsh prompt sources kept the absolute store path of whatever oh-my-posh existed at first-write time. zsh init does not embed the binary path, so zsh sessions stayed healthy and masked the issue across both upgrade paths. The sweep lives in `_nx_clear_stale_caches` (`.assets/lib/nx.sh`, renamed from `_nx_clear_pwsh_cache`) and is mirrored as `_phase_post_install_clear_stale_caches` in `nix/lib/phases/post_install.sh`; matrix row added to `.claude/rules/cross-shell-parity.md`. Segment caches (`*.omp.cache`) and `init.*.zsh` are left alone - they do not embed store paths.

## [1.10.5] - 2026-05-20

### Fixed

- `.assets/config/pwsh_cfg/profile_nix.ps1`'s fallback `function Prompt` now only defines itself when both `$env:POSH_SHELL` is unset and `~/.nix-profile/bin/starship` is absent. The unconditional definition clobbered the oh-my-posh prompt that `~/.config/powershell/profile.ps1` had just installed (init runs *before* the dot-source of `profile_base.ps1`), so shells opened with a hand-rolled fallback (visually close to `base.omp.json`) instead of the configured `theme.omp.json`. `$env:POSH_THEME` is only populated at first prompt render and is empty during profile load, hence the `$env:POSH_SHELL` probe.

## [1.10.4] - 2026-05-15

### Added

- `phase_bootstrap_refresh_repo` (`nix/lib/phases/bootstrap.sh`) now switches to the remote's default branch when the upstream is gone (PR merged + auto-deleted on GitHub) and re-execs `nix/setup.sh`. Refuses on uncommitted changes or HEAD commits not on default. Regression suite at `tests/bats/test_bootstrap_refresh.bats`.

### Changed

- Refreshed test-case counters in `docs/standards.md`, `docs/index.md`, `docs/decisions.md`, and `docs/architecture.md` to match the live count (489 bats + 142 Pester = 631 cases across 33 files) after `tests/bats/test_bootstrap_refresh.bats` shipped with the new bootstrap recovery.

### Fixed

- The `# :locale` block in `.assets/lib/{nx_profile,env_block}.sh` and the pwsh `nix:locale` mirror now branches by distro layout - `LOCALE_ARCHIVE` for archive distros (Debian, RHEL), `LOCPATH` for per-directory (Fedora, Alpine). The two are mutually exclusive in glibc; v1.10.3's unconditional `LOCPATH` broke nix-glibc locale lookup on Debian.
- `phase_bootstrap_refresh_repo` no longer prints `fatal: ambiguous argument 'origin/<branch>'` and crashes when the local remote-tracking ref is stale. Two unguarded sites (`git rev-parse "$upstream"`, `git reset --hard "$upstream"`) now use `--verify` and `if !` warn-and-return-0. The reconstruction-from-branch-config path that handles `@{upstream}` resolution failure now guards each `var="$(git config ...)"` with `|| var=""` and short-circuits on detached HEAD - the unguarded form took down all CI jobs at the bootstrap phase under `set -e`.
- The `# :oh-my-posh` block in `.assets/lib/nx_profile.sh` now gates the bash `eval` on `BASH_VERSINFO[0] >= 4` so macOS legacy `/bin/bash` 3.2 sessions stay clean instead of erroring on every shell start. `nix/configure/omp.sh` prints a yellow warning at install when `/bin/bash` is older than 4.

## [1.10.3] - 2026-05-15

### Changed

- `tests/hooks/check_changelog.py` now auto-reorders `### Section` headings inside each `## [...]` release to the canonical `Added -> Changed -> Fixed -> Removed -> Security -> Deprecated` sequence, writing the file in place and exiting non-zero so the caller knows to re-stage. Per-section trailing blanks are stripped and rejoined with a single blank-line separator; the block's original trailing blank-line count (the visual gap before the next `##` heading) is preserved. The auto-fix refuses to run when the same `### Section` appears twice inside one release - that is the deleted-`## [version]`-header symptom and merging would hide the cause; `validate_headings` still surfaces it as an error. Replaces the previous notify-and-make-the-agent-fix-it-themselves loop, which cost orders of magnitude more for what is mechanically a stable swap.
- `tests/hooks/check_bash32.py` now scans every nix-path file documented in `ARCHITECTURE.md` §12.1 instead of a hand-curated subset. Adds the `nix/lib/io.sh`, `nix/lib/phases/*.sh`, `nix/uninstall.sh`, all `.assets/lib/*.sh`, and the full `.assets/config/shell_cfg/*.sh` set under macOS bash 3.2 / BSD awk / BSD sed enforcement - the prior list missed `env_block.sh`, `nx_profile.sh`, `nx_doctor.sh`, `helpers.sh`, `certs.sh`, `install_record.sh`, `setup_log.sh`, `vscode.sh`, the entire phase library, and `nix/uninstall.sh`. Adds a new rule that flags `awk -v <NAME>=` where `<NAME>` is in a multi-line-suspect list (`replacement|new_block|block|content|body|payload|rendered|markdown|html|json|yaml|lines|text|doc`) - the bug shape that caused the wipe below. Pattern prevention complements the behavioral test under POSIX-strict awk (`test_profile_block.bats`).
- `tests/hooks/run_bats.py` per-file wall-clock timeout bumped from 60s to 120s. `test_nx_doctor.bats` runs ~40s standalone and tipped over the 60s ceiling under `xargs -P 4` parallel CPU contention (other heavy files in the same wave: `test_nix_setup.bats` ~30s, `test_nx_commands.bats` ~27s). 120s preserves the hang-prevention purpose - any bats file legitimately running over 2 minutes has a real bug - while accommodating parallel-load slowdown without false-positive timeouts. The `TIMEOUT after Xs` log message now reflects the actual configured value.
- `tests/hooks/run_bats.py` multi-file path now parses each child's TAP output and prints a final summary: `>>> [bats] SUMMARY: N passed, M failed (K skipped) across F file(s) in Ts`. When any test fails, lists the offending file(s) (with rc) and the failing test names underneath. Replaces `xargs -P 4 sh -c '...'` with a `concurrent.futures.ThreadPoolExecutor` so each child's stdout can be captured and emitted as one block - the prior parallel runs interleaved bats lines into unreadable noise. Single-file path is unchanged (streams directly without buffering or summary).
- Refreshed bats test-case counters in `docs/standards.md` and `docs/decisions.md` to match the live count (480 bats + 142 Pester = 622 cases) after the new `test_profile_block.bats` regression cases for the BSD-awk wipe shipped with the fix below.
- Rearranged `nix/setup.sh` script execution examples to better reflect the most common usage patterns.

### Fixed

- `nx profile regenerate` no longer wipes `~/.bashrc` / `~/.zshrc` to empty on macOS (BSD awk). The REPLACE path in `manage_block` (`.assets/lib/profile_block.sh`) passed the rendered managed block to awk via `-v replacement="$new_block"`, but `$new_block` is multi-line and BSD/POSIX awk reject any `-v` value containing a literal newline (`newline in string ... at source line 1`). awk emitted nothing, the pipeline still exited 0 (no pipefail), and `mv -f $tmp $rc` overwrote the rc with empty content - exactly the symptom the v1.10.2 release surfaced once the wider env-block content reached more users. Switched to `NEW_BLOCK="$new_block" awk ... 'ENVIRON["NEW_BLOCK"]'` (POSIX-compatible; both BSD and GNU awk accept any string value via `ENVIRON[]`). Latent since the file was first written; only triggers on regenerate (count > 0) when a managed block already exists, which macOS CI's fresh-install path never exercises.
- `manage_block` (`.assets/lib/profile_block.sh`) now refuses to overwrite the rc when awk produces empty output from a non-empty source. Defense-in-depth so a future portability bug of the same shape cannot silently truncate a user's profile - the original wipe goes through `mv -f $tmp $rc` regardless of pipeline exit status, which is the silent-failure path the guard closes. Implemented as a `[ -s "$rc" ] && [ ! -s "$tmp" ]` check after the original single-pipeline `awk | normalize_trailing > tmp` shape (an earlier temp-file + PIPESTATUS-aware variant added two extra `mktemp`/`wc` invocations per upsert and pushed `test_nx_doctor.bats` over the per-file timeout under parallel-test load).
- Starship oh-my-posh-look-alike profiles (`.assets/config/starship_cfg/omp_base.toml`, `omp_nerd.toml`) now render the git-status indicators with the trailing space attached to each symbol instead of one trailing space on the whole `$all_status$ahead_behind` group. With multiple statuses present (e.g. modified + staged + ahead) the prior single-space layout collided the symbols; per-symbol spacing matches the omp themes' visual rhythm. `omp_base.toml` also drops the bold around `$branch` to align with `omp_nerd.toml`.
- The env:managed block (and its pwsh `nix:locale` mirror in `_aliases_nix.ps1`) now exports `LOCPATH=/usr/lib/locale` on Linux distros that ship per-directory locale data without a bundled `locale-archive` file (Fedora, modern Ubuntu/Debian). Without it, nix-glibc binaries (e.g. `~/.nix-profile/bin/man`) print `can't set the locale; make sure $LC_* and $LANG are correct` on every invocation - nix-glibc's default search path doesn't include `/usr/lib/locale`. Gated on the directory existing so it's an automatic no-op on macOS, NixOS (where `LOCALE_ARCHIVE` already wins), and containers without locales installed. `nx profile uninstall` cleans up the new pwsh region too.

## [1.10.2] - 2026-05-14

### Changed

- Bumped CI tooling: `astral-sh/setup-uv` to 0.11.13 in `docs-gh-pages.yml` and `repo_checks.yml`; `ruff-pre-commit` to v0.15.13 in `.pre-commit-config.yaml`. Refreshed `uv.lock` (`prek` 0.3.13 → 0.4.0, `ruff` 0.15.12 → 0.15.13, `idna`, `pymdown-extensions`, `requests` patch bumps).
- Refreshed bats test-case counters in `docs/standards.md` and `docs/decisions.md` to match the live count (478 bats + 142 Pester = 620 cases) after the new `test_profile_migration.bats` regression cases shipped with the fix below.

### Fixed

- `nx profile regenerate` now always emits the `# :local path` PATH section in the `env:managed` block. Previously a heuristic in `_nx_profile_regenerate` / `_nx_profile_render_blocks` (`.assets/lib/nx_profile.sh`) bare-substring-grepped for `.local/bin` outside managed blocks and skipped the section if found, on the assumption that the user had already added `~/.local/bin` to `PATH`. The heuristic misfired on lines that referenced `.local/bin/<bin>` without modifying PATH (the uv-completion `eval "$($HOME/.local/bin/uv generate-shell-completion zsh)"` written by `setup_profile_user.zsh`, copilot-install probes, comments) - the env block then rendered empty and `~/.local/bin/copilot`, `~/.local/bin/az` etc. were unreachable in new zsh shells on macOS. The runtime case-guard `case ":$PATH:" in *":$HOME/.local/bin:"*) ;; ...` already makes the addition idempotent, so the heuristic was unnecessary; removing it brings `_nx_render_env_block` into actual byte-equivalence with `render_env_block` in `.assets/lib/env_block.sh` (the legacy zsh setup path, which has always emitted unconditionally). Cross-shell parity: bash and zsh both consume the fixed function; the pwsh `_aliases_nix.ps1` does not currently add `~/.local/bin` to `$env:PATH` (pre-existing asymmetry, tracked separately).

## [1.10.1] - 2026-05-14

### Added

- `prepare-release` skill: Phase 1.6 test-stats drift sweep with bundled `test_stats.py` helper. `scan` emits JSON of current bats / Pester file and case counts; `audit` walks a curated `STAT_LOCATIONS` table and flags numeric callouts in `docs/standards.md`, `docs/index.md`, and `ARCHITECTURE.md` that disagree with live counts. Phase fires only when `tests/` files changed since the last tag, so future releases catch stale "N test files / N test cases" callouts before they ship.

### Changed

- Catch blocks in `wsl/wsl_setup.ps1` (distro-install, distro-check, scope-resolution, base-setup, github-ssh) and the JSON-parse catches in `Invoke-WslDistroCheck` now log via `Show-LogContext -Message "Phase: '<name>'; $_" -Level ERROR -ErrorStackTrace $_.ScriptStackTrace`. The `-ErrorStackTrace` argument re-bases the log line's framing to the actual throw site instead of the catch site, so transcripts point at the inner function and file:line where the failure originated. Previously each catch only emitted `$_.Exception.Message` and the surrounding context was lost - exactly the information that would have pointed at `Resolve-ScopeDeps` instead of `Resolve-WslDistroScopes` in the bug below.
- Refreshed test-suite, hook-count, and Pester per-file counters in `docs/standards.md`, `docs/index.md`, `docs/enterprise.md`, `docs/decisions.md`, `docs/architecture.md`, and `ARCHITECTURE.md` to match the live counts (32 unit test files / 619 cases; WslSetupPhases.Tests.ps1 at 52 tests; pre-commit at 24 hooks). Several of these had been stale since 1.7.x. Surfaced by the new `prepare-release` Phase 1.6 audit.

### Fixed

- `wsl/wsl_setup.ps1` no longer crashes with the misleading `Cannot bind argument to parameter 'ScopeSet' because it is an empty collection` (attributed to `Resolve-WslDistroScopes` at line 231) when a fresh distro is set up with no `-Scope` and no auto-detectable scopes. Root cause was inside `modules/utils-setup/Functions/scopes.ps1`: `Resolve-ScopeDeps` and `Get-SortedScopes` declared `[Parameter(Mandatory)]` on their `ScopeSet` HashSet without `[AllowEmptyCollection()]`, so PowerShell rejected the empty set the parent function legitimately built. PowerShell surfaced the binding failure at the *outer* caller's line, which obscured the actual culprit. Both functions now accept empty input; `Get-SortedScopes` and `Resolve-WslDistroScopes` use `Write-Output -NoEnumerate` so the empty `[string[]]` is preserved through the function boundary instead of unwrapping to `$null`.
- `Sync-WslSshKeys` (in `modules/utils-setup/Functions/wsl_phases.ps1`) now throws an actionable error when `$env:HOMEDRIVE` or `$env:HOMEPATH` is unset, naming the offending env var and the required values, instead of the cryptic `You cannot call a method on a null-valued expression` from the `.Replace(...)` chain that derives the `/mnt/...` SSH path.

## [1.10.0] - 2026-05-13

First chunked-review cycle of the certs shard. Adds `CURL_CA_BUNDLE` / `PIP_CERT` / `AWS_CA_BUNDLE` to the managed env blocks across bash, zsh, and PowerShell so corp-network users get cert verification automatically in tools that do not read the existing exports. Refactors consolidate duplicated probe and header-rendering logic; fixes restore long-broken npm cafile pinning on Debian/Ubuntu/fedora/opensuse.

### Added

- `CURL_CA_BUNDLE`, `PIP_CERT`, and `AWS_CA_BUNDLE` are now exported alongside `REQUESTS_CA_BUNDLE` / `SSL_CERT_FILE` in the bash, zsh, and PowerShell managed env blocks (gated on `~/.config/certs/ca-bundle.crt`). Corp-network users invoking `curl`, `pip`, or `aws` directly outside an env-aware tool wrapper now get cert verification automatically. The pwsh `nix:certs` region is also extended with `NODE_EXTRA_CA_CERTS`, `REQUESTS_CA_BUNDLE`, `SSL_CERT_FILE`, and (when gcloud is on PATH) `CLOUDSDK_CORE_CUSTOM_CA_CERTS_FILE`, mirroring the bash/zsh side that previously only landed via the static `setup_profile_user.ps1` blocks.

### Changed

- `_cert_probe_pinned` extracted into a new `.assets/lib/cert_probe.sh` (no other dependencies). Both `_check_cert_bundle` (in `nx_doctor.sh`) and `_io_curl_probe_pinned` (in `nix/lib/io.sh`) now source it - previously the `openssl s_client -CAfile` invocation was duplicated with subtly different stdin handling. cert_probe.sh joins the synced lib-files set so it is available in `~/.config/nix-env/`.
- `_emit_cert_header` extracted as a single source of truth for the `# Issuer:`/`# Subject:`/`# Serial:`/`# Fingerprint:` header block written into `~/.config/certs/ca-custom.crt` and certifi bundles. Lives in `.assets/lib/certs.sh`; called from `merge_local_certs`, `cert_intercept`, and `fixcertpy` (the latter via `functions.sh`'s certs.sh source). Previously inlined byte-for-byte at all three sites with regression risk.
- `cert_intercept` moved from `.assets/config/shell_cfg/functions.sh` to `.assets/lib/certs.sh` (its natural home, alongside `build_ca_bundle` and `merge_local_certs`). `nix/lib/phases/nix_profile.sh` no longer sources `functions.sh` wholesale during the MITM probe path, eliminating a setup-environment leak (`sysinfo()` globals + interactive aliases). `functions.sh` re-sources `certs.sh` from the deployed `~/.config/shell/certs.sh` so the user-shell `cert_intercept` alias still works; `nix/configure/profiles.{sh,zsh}` and the legacy `setup_profile_user.zsh` deploy `certs.sh` alongside `functions.sh`.
- `merge_local_certs` (in `.assets/lib/certs.sh`) now emits a loud red message when openssl is unavailable, including the count of `.crt` files that were skipped under `<src_dir>`. Previously a single yellow line could scroll past during a multi-minute setup, leaving the user with a partial bundle and no signal that their local certs were ignored.
- `build_ca_bundle` on macOS now captures stderr from the `security find-certificate` Keychain queries and surfaces a loud red message when the rebuild yields an empty bundle but the security command emitted errors (locked / corrupt / sandbox-restricted Keychain). Previously the `[ -s ]` guard kept the prior bundle in place silently with no signal that the rebuild failed.

### Fixed

- `nix/configure/nodejs.sh` now wraps `npm config set cafile` with `_io_run`, so a real failure (read-only `~/.npmrc`, npm crash) is captured in setup.log and surfaced via `warn` rather than silently ignored. The system-wide-shell complement to `NODE_EXTRA_CA_CERTS` is now visibly broken when it breaks.
- `.assets/fix/fix_nodejs_certs.sh` now correctly detects whether `npm config get cafile` is unset by reading the value directly rather than substring-matching the full `npm config get` listing (the listing always contains the literal `cafile=null` even when unset, so the previous guard was always true and the body never ran). The root-scope branch also now ships explicit cafile paths for fedora (`/etc/pki/tls/certs/ca-bundle.crt`) and opensuse (`/etc/ssl/ca-bundle.pem`) that previously fell into the silent-skip catch-all. This has been a no-op since the fork (April 2026) on Debian/Ubuntu and a silent skip on fedora/opensuse since introduction.
- `nx doctor`'s `cert_bundle` check now flags a missing `~/.config/certs/ca-bundle.crt` whenever the cert dir exists, regardless of the MITM probe path (previously the check returned `pass` when `ca-custom.crt` was absent under `NX_DOCTOR_SKIP_NETWORK=1` or when the Mozilla bundle / openssl was unavailable, hiding the broken state where shell `:certs` exports silently no-op).
- `wsl/wsl_certs_add.ps1` now merges intercepted certs into the in-distro `~/.config/certs/ca-custom.crt` via `merge_local_certs` (serial-aware, idempotent) instead of overwriting the file. A previous in-distro `cert_intercept` run that captured certs unreachable from the Windows host (e.g. internal endpoints) is no longer silently lost when the host-side script re-runs.

## [1.9.0] - 2026-05-12

Drops the `gcloud` scope from Nix and reinstates it via the official tarball into `$HOME/google-cloud-sdk`, restoring native `gcloud components install` (Nix's "managed by external package manager" marker had blocked it). `gke-gcloud-auth-plugin` is auto-coupled when `k8s_base` is in scope.

### Added

- `gke-gcloud-auth-plugin` is now auto-installed when both the `gcloud` and `k8s_base` scopes are active (the plugin is the standard kubectl auth path for GKE clusters). Installation happens via `gcloud components install` against the new tarball install (see `Changed` below); no auto-coupling for any other component.
- `nix/configure/gcloud_remove.sh` cleanup hook: prompts to remove `$HOME/google-cloud-sdk` when the `gcloud` scope is dropped via `nix/setup.sh --remove gcloud`. Mirrors the conda/nodejs/python remove hooks (interactive prompt, `--unattended` skip, non-tty short-circuit). User config under `~/.config/gcloud/` is preserved.

### Changed

- **`gcloud` scope is now installed via the official Google Cloud CLI tarball into `$HOME/google-cloud-sdk` instead of via Nix.** Nix's `google-cloud-sdk` writes a "managed by external package manager" marker that makes `gcloud components install` refuse, blocking `gke-gcloud-auth-plugin` (needed for GKE kubectl auth). The tarball install behaves like a plain user-space tool: `gcloud components install` works natively, `gcloud components update` self-updates the SDK, and the bundled Python (CLI 422+) removes any system-Python dependency. The scope name is unchanged; `nix/scopes/gcloud.nix` now carries the `# bins: (external-installer)` sentinel (mirroring `conda.nix`). Re-runs of `nix/setup.sh` are a skip-if-installed no-op - users refresh explicitly via `gcloud components update` (a future `nx upgrade --all` flag is tracked in `design/followups.md`). A pre-existing system gcloud (e.g., `apt install google-cloud-cli`) is silently shadowed by the tarball install via PATH precedence; no migration is performed for users on the old nix-managed gcloud.
- The `:gcloud` env-block section now adds `$HOME/google-cloud-sdk/bin` to PATH and sources the bundled `completion.bash.inc` / `completion.zsh.inc` for the matching shell. Mirrored to PowerShell as a new `nix:gcloud` profile region (PATH-prepend only; gcloud ships no first-class pwsh completer).

### Fixed

- `tests/hooks/check_changelog.py` `_validate_section_order` now flags duplicate `### <Section>` headings within a release (in addition to the existing ordering check) and points at the likely cause - a deleted `## [version]` header above. Replaces the confusing "Added must come before Changed" symptom that fires when an Edit silently merges two release sections.
- `prepare-release` skill scripts (`extract.py`, `cspell_words.py`) now self-route through `uv run` via `#!/usr/bin/env -S uv run python3` shebangs, picking up the project's Python 3.14 instead of failing on a system `python3` older than 3.14 (the scripts use PEP 758 multi-exception syntax).

## [1.8.1] - 2026-05-12

### Added

- `ruff` as a dev dependency for Python linting and formatting (config under `[tool.ruff]` in `pyproject.toml`).
- `prepare-release` skill: Phase 1.5 cspell sweep with bundled `cspell_words.py` helper (`scan` emits JSON of unknown words for agent classification; `add` writes approved words sorted into `project-words.txt`). Removes the post-Phase-4 amend cycle when new vocabulary lands in release docs.

### Changed

- Bumped dev dependencies (`prek`, `requests`, `urllib3`, `idna`, `pathspec`, `backrefs`)
- Pinned `astral-sh/setup-uv` to 0.11.11 in CI workflows.

## [1.8.0] - 2026-05-12

Three contributor-facing skills join the agent toolkit: `grill-with-docs` for design grilling, `slide-deck-builder` for reveal.js technical decks, and `prepare-release` for end-to-end release prep with interactive semver verification. Plus a `make slides-update-check` helper for tracking vendored reveal.js drift.

### Added

- `grill-with-docs` skill - interview-style design grilling that updates `CONTEXT.md` and ADRs inline. Slash command `/grill-with-docs`; auto-invocation disabled.
- `slide-deck-builder` skill - reveal.js single-file deck builder with a dark-theme + semantic-accent design system. Operates on `docs/slides/index.html`; companion references for components and maintenance loaded on demand.
- `prepare-release` skill - 5-phase end-to-end release prep with interactive semver verification: composes CHANGELOG, consolidates the branch by Conventional Commits prefix via soft-reset, pushes, creates or updates the PR. Bundled `extract.py` keeps the agent out of the 100+ KB CHANGELOG.
- `make slides-update-check` Makefile target - compares the pinned `reveal.js` version in `docs/slides/index.html` against the latest GitHub release; uses `gh auth token` when available.

### Changed

- `.claude/skills/` excluded from markdownlint (via `.markdownlintignore` + `.pre-commit-config.yaml`) and cspell (via `.cspell.json`) so future skill imports drop in verbatim.
- `tests/hooks/check_changelog.py` `SECTION_ORDER` extended to cover `Removed`, `Security`, and `Deprecated` (previously only enforced order for `Added`/`Changed`/`Fixed`).

### Fixed

- `tests/hooks/validate_docs_words.py` now correctly skips dotfile/dotdir paths from `.cspell.json` `ignorePaths` - `lstrip("./")` was mangling `.claude/...` patterns; replaced with `removeprefix("./")`.

## [1.7.2] - 2026-05-10

Lands the 14 nx-cli review-cycle fixes from the second chunked-review cycle (`.wolf/reviews/2026-05-09-nx-cli.json`) plus the FU-003 implementation that closes a long-deferred architecture-review item: a new `nx profile regenerate --dry-run --shell <bash|zsh>` flag powering a `managed_block_drift` doctor check that catches manual edits and version skew in the `nix:managed` / `env:managed` rc blocks (something `shell_profile`, which only audits markers, cannot see). FU-003 was also the architectural unblocker for accepted.md A-001 (F-014) - the "single-use, don't abstract" defer rationale evaporated the moment the new drift check became a second caller of the timeout-resolution helper, so `_dr_timeout_cmd` extraction now ships in this same release. Plus two test-quality hook updates surfaced by the macOS leg of CI on PR #25: `check_bash32`'s `sed -i` rule was broadened to also catch the GNU-only form (`sed -i 'pattern'` with no extension argument) that slipped through the previous BSD-only check and broke macOS CI, and the overstrict `sed { cmd; cmd; }` BSD-grouping rule was dropped after macOS-15 CI proved modern BSD sed (Sonoma+, FreeBSD 12+) handles it correctly. Local `make lint` + `make test-unit` clean.

### Added

- `nx profile regenerate --dry-run --shell <bash|zsh>` renders both managed blocks (`env:managed`, `nix:managed`) to stdout without modifying any rc file [FU-003]. Output is byte-identical to what `manage_block upsert` would write into the rc file, including the `# >>> X >>>` / `# <<< X <<<` tag wrappers, so `diff` against an extracted rc-block comparison is structural rather than stylistic. Requires `--shell` (no implicit shell default) so the rendered output is deterministic and test-parity-safe. Useful for ad-hoc `diff <(nx profile regenerate --dry-run --shell bash) <(awk '...' ~/.bashrc)` debugging plus the new `managed_block_drift` doctor check.
- `managed_block_drift` doctor check [FU-003, closes 2026-05-02 architecture-review item #6]. Catches manual edits and version skew in the `# >>> nix:managed >>>` and `# >>> env:managed >>>` blocks that `shell_profile` (which only audits markers) cannot see. Shells out to `nx profile regenerate --dry-run --shell <bash|zsh>` and diffs both blocks against the invoking shell's rc file extracted via `awk '/^# >>> X >>>$/,/^# <<< X <<<$/'`. PASS when both blocks match; FAIL when either drifts (`run nx profile regenerate to update`); WARN when nx isn't callable (`run nx self sync to populate $ENV_DIR/nx.sh`); silent skip when rc file or markers are absent (`shell_profile` already owns those signals - no double-reporting). Preserves `nx_doctor.sh`'s standalone-after-install property (ARCHITECTURE.md §5) by shelling out to the dry-run subprocess rather than sourcing `nx_profile.sh` for direct access to `_nx_render_*_block`.

### Changed

- **`check_bash32` `sed -i` rule broadened to catch any `-i` form**, not just the BSD-only `sed -i ''` shape. The previous rule's regex matched only the BSD form (mandatory extension argument); the GNU-only form `sed -i 's/.../.../'` (no extension argument, fails on BSD/macOS) slipped through and broke the macOS leg of CI on PR #25. New regex catches `-i ''`, `-i.bak`, and bare `-i` uniformly. Project contract for nix-path code is now: always use `sed ... > tmp && mv tmp file` - removes the "which sed dialect am I writing for?" question from the entire portability surface.
- **Overstrict `sed { cmd; cmd; }` BSD-grouping rule dropped from `check_bash32`.** The rule fired on `sed -n '/from/,/to/{ /skip/d; p; }' file` claiming the form fails on BSD sed (the only in-tree match was `tests/bats/test_uninstaller.bats:10`). macOS-15 CI on PR #25 actually ran that test and all 7 visible tests passed - modern BSD sed handles `;` as a command separator inside `{}` correctly. Removing rather than tightening: the more useful job (catching the GNU-only `sed -i` form) is now done by the broadened rule above. After this, `make lint-all` shows 23 Passed / 0 Failed / 0 Skipped.
- **`managed_block_drift` bats tests now use a portable sed pattern.** The two drift-fail cases initially used `sed -i 's|...|...|'` (GNU form, breaks on BSD) and got caught by the macOS leg of CI on PR #25. Switched to a tmp-file rewrite (`sed ... > tmp && mv tmp file`) which is identical across both implementations - this shape is now the project-wide convention enforced by the broadened hook above.

### Fixed

- `helpers.sh` no longer leaks `auth_status`, `gh_user`, `gh_cfg`, and `status_code` into callers' environments [F-001]. Pure additive `local` declarations in `gh_login_user` and `download_file`; no behavior change.
- `scopes.sh` no longer leaks loop/intermediate variables into the caller [F-002]. Added `local rules rule trigger a _l` to `resolve_scope_deps`, `local valid s v` to `validate_scopes`, and an `unset _l` after the two file-level read loops at sourcing time.
- Renamed `sort_scopes`'s output array `sorted_scopes` to `_scope_sorted` for naming-convention consistency with the `_scope_set` input contract [F-003]. Coordinated rename across `.assets/lib/scopes.sh` and the four caller files (`.assets/scripts/linux_setup.sh`, `nix/setup.sh`, `nix/lib/phases/{configure,post_install,scopes,summary}.sh`) plus `tests/bats/test_scopes.bats`. The `_` prefix marks it as reserved by the module so callers don't accidentally shadow it.
- Extracted `_nx_filter_scope_args <action> <args...>` helper into `nx.sh`, replacing the duplicated inline scope-aware filter loops in `_nx_pkg_install` and `_nx_pkg_remove` [F-006]. Helper returns un-managed pkgs to stdout, emits "already in scope" / "managed by scope" warnings to stderr - testable in isolation now (closes FU-001 from the 2026-05-09 test-quality cycle). Subsumes F-005's request for an `_nx_lookup_pkg_scope` helper since the lookup is now centralized.
- Fixed false-positive scope detection when a pkg name is a regex prefix of another scope pkg [F-004]. Previously `_nx_filter_scope_args` interpolated the user-supplied name into a `grep` regex (`grep -m1 "^${p}\t"`), so `nx install python3` would falsely match `python311` and refuse to install. Replaced with `awk -F$'\t' '$1==p'` which is regex-free and explicit about the column-1 equality check. Added regression test in `test_nx_scope.bats` covering the `python3` vs `python311` case.
- Introduced `_nx_has_cmd <name> [name...]` test-seam helper in `nx_doctor.sh` and `scopes.sh` [F-007]. Replaces direct `command -v` calls in 5 doctor checks (`_check_nix_available`, `_check_flake_lock`, `_check_install_record`, `_check_scope_binaries`, `_check_scope_bins_in_profile`, `_check_cert_bundle`, `_check_nix_profile`) and the scopes.sh sourcing-time `jq` check. Tests can stub the single helper instead of overriding the bash `command` builtin per check. Helper deliberately duplicated across the two files (rather than shared) to keep both standalone per ARCHITECTURE.md §5. Closes FU-002 from the 2026-05-09 test-quality cycle. `_check_version_skew` is intentionally NOT migrated - it's deferred per accepted.md A-001 (F-014).
- **`nx scope remove <base-managed-scope>` now warns instead of silently no-op'ing** [F-008]. The remove arm in `_nx_scope_dispatch` previously had a dead-branch `:` no-op when the user removed a base-managed scope (e.g. `python`); the user got no signal that the scope would be re-added on the next `nix/setup.sh` run unless they also passed `--remove`. Now emits a yellow stderr warning with that exact context. Adds a bats case asserting the warning text appears.
- **`_pb_short`, `_pb_count_either`, and `_pb_doctor_one` hoisted to module scope in `nx_profile.sh`** [F-009]. The three helpers were previously defined inside `_nx_profile_dispatch`, which means bash re-declared them on every `nx profile <verb>` call in the user's interactive shell (function definitions are global regardless of lexical context, but the re-execution still costs parse time). Now defined once at source time. The `_pb_doctor_one -> _pb_ok` write still works via bash dynamic scoping (the dispatcher's `local _pb_ok` is visible to the helper). No pwsh equivalent: `_aliases_nix.ps1` has no comparable nested-doctor pattern.
- **`nx self update` warns loudly when finishing a tarball clone** [F-010]. Previously the tarball-update path ended with a soft "Run `nx setup` from the new clone to update install record" line - easy to miss, and the user's `nx` would still resolve to the old tarball path until they noticed. Now emits two yellow `[warn]` lines on stderr that explicitly state the upgrade is NOT complete and that the install record still points at the old tarball path. Same content, much louder signal.
- **`_io_pwsh_nop` shell-safety contract documented in `helpers.sh`** [F-011]. Added a 12-line caller-contract comment block clarifying that the helper does NOT escape its arguments: script-form args are interpolated verbatim into a pwsh `& "<path>" <args>` command line, so callers must pass repo-controlled, shell-safe strings only. For user-supplied or dynamic values, callers should pre-escape or route through the `-c` form. Pure-docs change; no behavior delta.
- **`_check_shell_profile` XOR-vs-AND semantics documented inline** [F-012]. Added an 8-line comment in `nx_doctor.sh` clarifying that the `_new_count + _legacy_count` sum encodes a deliberate XOR-vs-AND distinction: legacy block alone OR new block alone is PASS (transitional/post-migration), but both present (or any block kind appearing >1 times) is FAIL because every present block would execute on every shell start. Explicitly tells future readers not to simplify the sum into a single grep without preserving this distinction.
- **Runnable-examples blocks added to `nx_pkg.sh`, `nx_scope.sh`, `nx_profile.sh`, `nx_lifecycle.sh`** [F-013]. The four sourced `nx_*.sh` family files were missing the `: '...'` block after their shebang-equivalent header that the project requires for every executable `.sh`. Added a short copy-pasteable `nx_main <verb> ...` set per file matching the verbs the file actually dispatches. Brings the family files into compliance with the rule already enforced on entry-point scripts.
- Extracted `_dr_timeout_cmd <secs>` helper in `nx_doctor.sh` [F-014, closes accepted.md A-001]. Replaces the duplicated `timeout`/`gtimeout`/no-op resolution previously inlined in `_check_version_skew` and now also consumed by the new `_check_managed_block_drift`. Originally deferred ("single-use, don't abstract"); the new check became a second caller, so the abstraction now pays for itself. Helper echoes `"timeout <secs>"` / `"gtimeout <secs>"` / empty depending on availability; the `printf` deliberately omits a trailing newline so the unquoted-in-command-position expansion stays clean (an empty result yields no extra argv slot).
- **Dropped `command -v <shell>` guards that silently skipped rc regeneration** in `nx_profile.sh` [F-015]. Both `_nx_profile_regenerate` (the per-rc loop) and `_nx_profile_dispatch` (which built `_pb_rc_files`) used `command -v bash &>/dev/null` / `command -v zsh &>/dev/null` to decide whether to touch `~/.bashrc` / `~/.zshrc`. The rc file's existence on disk is the authoritative signal - whether the corresponding shell binary happens to be on PATH at regenerate time is irrelevant (a user can edit `.zshrc` from a bash session for a zsh they'll install later, and many distros install bash-vs-zsh asymmetrically). Now the loop only checks `[ -f "$_rc" ]`, and `_pb_rc_files` is unconditionally `("$HOME/.bashrc" "$HOME/.zshrc")`. Closes a class of "regenerate did nothing and didn't say why" bugs.
- **Removed `2>/dev/null` from `[ "$count" -eq/-gt N ]` checks in `manage_block`** [F-016]. The redirects were boilerplate-by-habit; `[ ... -eq/-gt ... ]` only writes to stderr when its operands aren't valid integers, and `_pb_count_occurrences` is guaranteed to return a non-negative integer (it's a `grep -c` result). The redirect was hiding a bug class rather than handling one. Three sites in `profile_block.sh` cleaned up; no behavior change.

## [1.7.1] - 2026-05-09

Lands the 16 fix commits from the first end-to-end cycle of the chunked agentic-review framework on the `test-quality` shard. v1.7.0 introduced the framework and reported the cycle's outcome as evidence the workflow held together; this patch ships the actual diffs. Every change is under `tests/` - no production code touched - and every commit references its source finding ID (`F-NNN`) so the audit trail back to `.wolf/reviews/2026-05-09-test-quality.json` stays intact post-merge. The verifier subagent confirmed all 16 as root-cause fixes (zero symptom-only, zero scope-creep, zero regression-risk); local `make lint` + `make test-unit` clean (456 bats + 139 Pester).

### Changed

- **`_run_completion` in `test_completions.bats` no longer forks `bash -c`** [F-009]. Previous helper built `COMP_WORDS` via shell-string interpolation embedded in a `bash -c` payload at quote level 3+; any apostrophe or backslash in the input would silently break the array initialization (the test would falsely pass with empty `COMP_WORDS`, hiding the very scenario being tested). Refactored to source the completer once in `setup()` and call `_nx_completions` in the parent shell with `COMP_WORDS` as positional args - eliminates the quoting bug class entirely and removes per-test subprocess overhead.
- **`_ir_flush` stable-timestamp tests replace `sleep 1.1` with a `date` function override** (`tests/bats/test_install_record.bats`) [F-006]. Previous tests relied on wall-time elapse to prove `installed_at` wasn't regenerated on a second `_ir_flush` call - cost ~2.2s per `make test-unit` run for a property a function override can verify deterministically. New approach overrides `date` with a counter file and asserts `stamp_counter == 1` after the second flush, which is strictly stronger coverage than "the timestamp value didn't change" (catches the case where `date` was called but happened to return the same value).
- **Inline `pwsh -Command` heredoc extracted to a reusable helper** (`tests/pester/_helpers/Invoke-WslSetupScenario.ps1`, new) [F-011]. The `DNS failure halts execution` test in `WslSetup.Tests.ps1` previously embedded 30+ lines of inline PowerShell that re-imported modules, redefined mocks, and ran the script - fragile escaping, couldn't share `BeforeEach` mocks, expensive to maintain. Helper takes the test scenario as a parameter; future subprocess-bound scenarios reuse the harness instead of duplicating it. (Followup `FU-001` in `wsl-orchestration` proposes the deeper fix: refactor the production DNS check to throw instead of `exit 1` so no subprocess is needed at all - deferred because it crosses shard boundaries.)
- **`zsh removed on Linux when not installed anywhere` test runs deterministically on every host** (`tests/bats/test_nix_setup.bats`) [F-015]. Previous `command -v zsh && skip` bypassed the test on developer machines that have zsh installed; production logic uses `has_system_cmd` which is already stubbed elsewhere in the file. Now stubs both `has_system_cmd` and `command -v zsh` (production calls `command -v zsh` directly), so the test exercises the same code path on CI and on dev hosts with zsh present.

### Fixed

- **Test files now exercise production code paths instead of inline reimplementations** (`tests/bats/test_nx_pkgs.bats` [F-001], `tests/bats/test_nx_scope.bats` [F-002], `tests/bats/test_nx_commands.bats` [F-010]). The three highest-leverage fixes in the batch. `setup()` previously inlined nine helpers (`_nx_read_pkgs`, `_nx_write_pkgs`, `_nx_scope_pkgs`, `_nx_scopes`, `_nx_is_init`, `_nx_all_scope_pkgs`, `_nx_scope_edit_file`, plus the install/remove filtering pipelines and a 50-line `profile_block.sh` stub) and the tests then asserted against the inline copies - textbook "tests its own stub, not production" failure mode where any drift between the inline implementation and `nx.sh` / `profile_block.sh` would silently slip past CI. Tests now source real `.assets/lib/nx.sh` (via `NX_LIB_DIR` override) and drive `_nx_pkg_install` / `_nx_pkg_remove` / `_nx_scope_dispatch` directly with `_nx_apply` stubbed at the seam (matches the test-quality charter's "stub the seam, not the function that calls it" rule). The real `profile_block.sh` is found via `_nx_find_lib`'s `BASH_SOURCE`-based discovery so no path overrides are needed.
- **Stricter `_mock_nix_with_version` in `test_nx_doctor.bats`** [F-016]. Mock previously returned success for ALL nix invocations except `--version`, masking any future doctor regression that expects nix to fail. Now exits 1 on unexpected subcommands and explicitly opts in `--version`, `profile list`, `profile list --json` - mirrors the strict-mock pattern already established in `test_nix_setup.bats`.
- **`Sync-WslSshKeys` test now asserts the WSL→Windows copy half** (`tests/pester/WslSetupPhases.Tests.ps1`) [F-005]. Previously the `generates inside WSL then copies to Windows when both sides lack the key` test only verified `setup_ssh.sh` ran; the destination-path write the test name promised was never checked. Added `Should -Invoke` with a `-ParameterFilter` on the `cp` calls writing to `/mnt/<drive>/<homepath>/.ssh`, matching the production `cp` lines in `wsl_phases.ps1`.
- **`interactive declined` tests in three remove scripts now assert both messages** (`tests/bats/test_conda_remove.bats`, `test_nodejs_remove.bats`, `test_python_remove.bats`) [F-008]. Previous assertion accepted `Skipped` OR `retained` via `||`, meaning a refactor that dropped both messages would only fail elsewhere if other assertions caught it. Production always emits both phrases on the same line - the conjunction is the real contract.
- **`hash -r` added in `test_pwsh_nop.bats`'s `no pwsh anywhere` test** [F-013]. Without it, bash's command-hash cache could return a stale `pwsh` path even with PATH cleared - order-dependent flakiness that wouldn't reproduce on a single-test run. Now matches the discipline already used in `test_install_record.bats`.
- **`git_resolve_branch m resolves to master` test now actually requires master** (`tests/bats/test_git_aliases.bats`) [F-014]. Two near-identical test names previously obscured which test failed; the master test also accepted main OR master via "could be main or master depending on default", so the name lied. Both renamed to specify the precondition (`when only main exists` / `when only master exists`); master case now forces `git branch -M master` so the assertion is specific.
- **`Get-WslInstallVersion` test no longer asserts `Source -eq 'git'`** (`tests/pester/WslSetupPhases.Tests.ps1`) [F-012]. The comment said "shape only" but the assertion contradicted it - would fail on tarball/zip checkouts or unrecognized git worktrees. Dropped the brittle equality check; the shape assertions above it cover the test's intent.
- **`returns empty for empty set` Pester test renamed honestly** (`tests/pester/Scopes.Tests.ps1`) [F-004]. Body asserts `HaveCount 1` after adding `python` (PowerShell `Mandatory` validation rejects truly-empty collections); test name now reflects what's actually verified.
- **Contradictory assertion stack collapsed in `test_merge_local_certs.bats`** [F-007]. Block had `[[ "$cn1" -eq 2 ]]` followed by an explanation that the count is actually 1 followed by `[[ "$cn1" -ge 1 ]]` - the strict assertion was unreachable. Reduced to one `-ge 1` floor with one rationale sentence.
- **Vestigial `PATH="$BATS_TEST_DIRNAME:$PATH"` removed from `test_install_record.bats` teardown** [F-003]. Bats test directory contains `.bats` files (not executables) and isn't on PATH during setup; the assignment was a dead local in the teardown subshell, likely a leftover from a half-finished restore.

## [1.7.0] - 2026-05-09

The chunked agentic-review framework lands as the headline of this minor release: a manually-triggered, shard-scoped code review system that supplements the per-PR cycle with periodic structural review of the standing codebase. Per-PR review only sees the diff; this catches what's already there - drift, dead code, cross-shard inconsistencies, decisions that aged out. Nine shards with versioned charters; three subagents (reviewer / fixer / verifier) with restricted tool sets enforcing role separation; `/review` skill orchestrating five verbs (status / `<shard>` / next / act / fix); append-only mutable findings JSON; cross-cycle followups for "remember next time" items. First end-to-end cycle on the test-quality shard (lowest blast radius, picked deliberately) shipped 16 fixes; verifier confirmed all 16 root-causes; 4 cross-cycle followups captured. Plus three supporting changes: a new `check_md_html_tags` pre-commit hook (recurrence guard for the mkdocs HTML-preprocessor bug from 1.6.4); `markdownlint-cli2 --fix` enabled to auto-fix MD022/MD031/MD058 and similar structural rules; a cross-shell parity rule that activates on shell-init edits (recurrence guard for the v1.6.3 fnm self-heal incident where pwsh was forgotten). Plus a PDCA loops SVG diagram in the standards docs page, and a `design/` directory cleanup that retires the pre-framework one-off review-doc pattern.

### Added

- **Chunked agentic-review framework** (`.claude/skills/review/`, `.claude/agents/{reviewer,fixer,verifier}.md`, `design/reviews/`). Periodic, shard-scoped code review orthogonal to the per-PR cycle. Nine standing shards by concern: `certs` (cert/proxy path), `orchestration` (`nix/setup.sh` + phase library), `nx-cli` (sourced into user shells), `config-templates` (shell/pwsh/oh-my-posh), `system-installers` (root-required installers), `wsl-orchestration` (Windows-host PowerShell), `precommit-hooks`, `test-quality` (bats + Pester suites), and `enterprise-readiness` (cross-cutting posture lens). Each shard has a versioned charter under `design/reviews/charters/<shard>.md` defining: scope (file globs), "what good looks like" (narrative criteria), what NOT to flag (de-noise list), severity rubric (critical / high / medium / low), and categories (correctness / security / maintainability / testability / docs). Three subagents with restricted tool sets enforce role separation by construction: **reviewer** (`Read, Grep, Glob, Bash` only - cannot edit code; tool restriction is the bias-control mechanism), **fixer** (`Read, Edit, Write, Bash` - minimum-scope edits, one commit per finding, hard DONE marker is `make lint && make test-unit` clean - machine-verifiable, not LLM judgment), **verifier** (`Read, Grep, Bash` - independent second opinion on the fixer's diff cold, asks "did this address root cause or silence symptom?", escalates via report; cannot edit, cannot approve a PR). The `/review` skill orchestrates with five verbs dispatched from a single namespace: `status` (rotation table from `.wolf/reviews/state.json`), `<shard>` (spawn reviewer with charter + globs + open followups), `next` (auto-pick oldest from rotation state), `act <findings-path>` (triage each finding via `AskUserQuestion` apply/defer/dispute, then spawn fixer + verifier; defers/disputes accumulate in `design/reviews/accepted.md` so the next reviewer skips them), `fix <finding-id>` (single-finding retry after a verifier flag, auto-loads active findings JSON from state, prompts for revised guidance, runs fixer + verifier with `[F-NNN, retry-N]` commit suffix). Findings JSON is **append-only mutable**: original reviewer fields (`id`, `file`, `line`, `severity`, `category`, `finding`, `suggestion`) immutable; cycle agents add fields as the cycle progresses (`triage_decision`, `fixer_outcome`, `fixer_commit`, `retry_count`, `verifier_verdict`, `verifier_note`). Self-contained record per cycle. **Cross-cycle followups** persist in `.wolf/follow-ups/<home-shard>.json` (per-machine, gitignored - same lifetime convention as findings JSON): fixer emits structured followups in its final report; `/review act` writes them to the suggested home shard's file; next reviewer for that shard sees them as candidate findings; closure paths via triage (apply/defer/dispute), verifier auto-close (when the diff incidentally resolves a FU - independent bias-control check), or manual JSON edit. Cross-shard followups go to the suggested home shard's file, so a WSL refactor noticed during a test-quality fix lands in `wsl-orchestration.json`, not back in `test-quality.json`. **Manual trigger only** - no cron, no CI gate, no auto-merge. WSL distros idle-shutdown after ~8s so cron is unreliable; manual trigger also keeps the human in the loop on every cycle. Full rationale in `docs/decisions.md` "Process decisions" section; engineering-quality summary in `docs/standards.md` "Beyond automated gates: periodic review" section (with the PDCA loops SVG diagram). Charter refinement workflow documented in `design/reviews/README.md`: when triage surfaces patterns (repeated defers for the same reason, repeated severity downgrades, etc.), refine the charter from observed reality and bump the version. **First cycle on test-quality** (deliberately lowest blast radius, ~31 test files in scope) shipped 16 fixes across 16 commits in ~50 minutes of fixer time; verifier confirmed all 16 root-causes (zero symptom-only, zero scope-creep, zero regression-risk); fixer surfaced 4 cross-shard followups now living in `.wolf/follow-ups/{nx-cli,wsl-orchestration,test-quality}.json` for the next time those shards rotate. The `enterprise-readiness` shard is structurally distinct from the other eight: reviews *posture* (extension-point contracts, the maturity claims in `enterprise.md`, the org-scale benefits promised in `benefits.md`) under two binding constraints (standalone integrity must hold, no pollution by unused enterprise scaffolding); findings have three output paths instead of one (codebase fix, `docs/enterprise.md` content addition, or `design/enterprise_design.md` design-backlog entry); the `design-backlog` path records a *plan* this cycle - implementation happens in future PRs outside the review cycle.

- **`check_md_html_tags` pre-commit hook (`tests/hooks/check_md_html_tags.py`).** Forbids unbalanced tag-like `<...` substrings in `docs/*.md`. Python-Markdown's HTML preprocessor (used by mkdocs) runs BEFORE inline code-span detection, so a substring like `</dev/tty` inside backticks is still consumed as a malformed closing tag for element `dev`; the preprocessor scans forward looking for the closing `>` and silently eats subsequent table rows / headings / sections from the rendered output until it finds one. **Backticks do NOT protect against this** - the HTML pass runs first. Recurrence guard for the bug shape that silently truncated `docs/standards.md` via `` `read </dev/tty` `` in a table cell - second occurrence (prior fix recorded in 1.6.4 CHANGELOG entry; root cause + fix detail logged to `.wolf/buglog.json:bug-073` with the prevention rule for future sessions). Scoped to `docs/` only - the mkdocs-published surface; CHANGELOG and `design/` legitimately discuss the very pattern this forbids. Self-attestation escape via `<!-- md-tags-ok -->` for the rare legitimate edge case. Detects: `<` followed by alphanumeric/slash with no matching `>` on the same line, outside fenced code blocks. Accepts: balanced tags (`<div>...</div>`), autolinks (`<https://...>`, `<user@host>`), HTML entities (`&lt;`).

- **Cross-shell parity rule (`.claude/rules/cross-shell-parity.md`).** Activates on edits to bash/zsh shell-init or profile-rendering files (`.assets/lib/nx_profile.sh`, `.assets/config/shell_cfg/**`, `.assets/config/pwsh_cfg/**`, `nix/lib/phases/profiles.sh`). Forces a paired-file check: when changing one shell's behavior, identify the equivalent location on the others (bash/zsh `nx_profile.sh` ↔ pwsh `_aliases_nix.ps1` for the nix-managed profile region; per-tier alias files map likewise) and decide explicitly - mirror it, document an asymmetry inline (e.g., the `XDG_RUNTIME_DIR` self-heal correctly skips on native Windows pwsh because the var is unset there - the asymmetry IS the design and must be commented), or skip with a stated reason (e.g., bash `compdef` has no pwsh equivalent). Recurrence guard for the v1.6.3 fnm self-heal incident: the fix originally shipped for bash/zsh only; pwsh was forgotten and required a follow-up commit. Brief pointer in `.claude/CLAUDE.md` so the rule is discoverable; full paired-file map and three-outcomes flow live in the rule file itself.

- **PDCA loops SVG diagram in `docs/standards.md`** (`docs/assets/pdca-loops.svg`). Two side-by-side wheels visualizing the per-PR cycle (full PDCA - Plan / Do / Check / Act - one cycle per diff) alongside the chunked review cycle (Plan / Check / Act only - no Do, since the code already exists). Plan at 12 o'clock, clockwise to Do at 3, Check at 6, Act at 9; the right wheel's Do node and the two arcs touching it are dashed/faded to communicate "n/a." Hand-crafted SVG (mermaid is a Sugiyama DAG layout engine and produces a horizontal chain rather than a wheel for cyclic graphs - hand SVG is the honest path for the textbook PDCA visual). Uses explicit `#e8e8e8` strokes/text since SVG loaded via `<img>` can't inherit `currentColor` from the page CSS; works on the dark mkdocs Material theme.

### Changed

- **`markdownlint-cli2 --fix` mode enabled** in `.pre-commit-config.yaml`. Auto-fixes the structural-rule violations that previously required manual fix-and-re-stage cycles on every Markdown PR: MD022 (blanks around headings), MD031 (blanks around fences), MD058 (blanks around tables), MD009 (trailing whitespace), MD012 (multiple blank lines), MD038 (spaces inside code spans), MD047 (trailing newline), MD049/MD050 (emphasis/strong style), and similar normalization rules that don't require contextual judgment. Things that DO need judgment (MD040 missing fence language hint, MD041 missing top-level heading) still surface as failures for human input. ~80% of the recent Markdown fix-loops on this branch would have been auto-fixed by the new mode.

- **`design/` directory restructured** as the chunked-review framework supersedes the pre-framework one-off review-doc pattern. Five docs deleted: `review_2026-04-23.md` (one-off external snapshot, concerns shipped or addressed in `phase_1_self_contained`), `review_2026-05-02.md` (architecture review tracking 12 items, mostly shipped - the three pending items migrated to their proper homes: #6 `managed_block_drift` to `.wolf/follow-ups/nx-cli.json` as a per-machine followup, #12(a) `recommended.lock` folded into `enterprise_design.md` §8 as a fleet-coordination feature for a future minor, #11 cleanup scheduling already covered by `marker_rename_cleanup.md`), `phase_1_self_contained.md` (completed plan - all tasks shipped against v1.0+), `nix_path_review.md` (superseded by `review_2026-04-23` and resolved by `phase_1`), `implementation_plan.md` (older general plan, superseded by phase docs). `phase_2_enterprise_readiness.md` renamed to `enterprise_design.md` and de-phased: now positioned as the single design source of truth fed by the `enterprise-readiness` review shard's `design-backlog` findings, not a sequenced phase plan. `design/` post-cleanup contains four entries: `enterprise_design.md` (active design backlog), `enterprise_notes.md` (reference model for enterprise forks - consumed by `enterprise_design.md`), `marker_rename_cleanup.md` (unfinished transitional code cleanup with concrete 9-hunk plan), `reviews/` (framework artifacts: charters, accepted.md, shards.json, README). Net change: -1231 lines deleted across the five retired docs.

- **`enterprise-readiness` charter output paths split from 2 to 3.** Categories table gained a "Fix lands in" column. The previous `integration-side` category (which conflated "the user-facing doc needs new content" with "upstream needs to plan a new extension seam") split into `docs-update` (new content lands in `docs/enterprise.md` - org-side responsibility / risk / flow descriptions) and `design-backlog` (new extension-seam proposal lands in `design/enterprise_design.md` as a section in the existing template). Three explicit routing questions per finding: path 1 vs 2/3 ("does an org without this capability pay any cost?" - if yes, push to docs or design backlog), path 2 vs 3 ("is this org-side responsibility or upstream-design?" - first goes to enterprise.md, second goes to enterprise_design.md). `design-backlog` findings record a *plan* this cycle; the implementation happens in future PRs outside the review cycle - keeps the cycle bounded (~30-60 min) while letting design proposals accumulate without context-switching to implementation.

## [1.6.4] - 2026-05-09

Cross-version upgrade walk pipeline + the `--env-only` bug it surfaced. The walk -- a sequential CI workflow that installs every released tag, switches the repo to HEAD, runs `nx setup`, and verifies the result -- catches a class of regression the platform matrix can't: a refactor on HEAD that breaks the migration path from a real installed version. Locally validated against v1.5.0 → v1.6.3 (10/10 PASS); v1.1.0 still fails verify because it predates the family-file split, which sets the upgrade-supported floor at v1.2.0 (workflow + Make target default a tighter floor of v1.5.0 to match what's actually deployed). Plus a complete restructure of the Quality & Testing docs page so the same backpressure framing the project sells to developers also describes how the codebase enforces itself.

### Added

- **Cross-version upgrade walk pipeline (`.github/workflows/test_upgrade_walk.yml` + `.github/scripts/upgrade_walk.sh`).** New CI workflow that walks every released tag newest → oldest in a single sequential job, installs at the old version, switches the repo to HEAD, runs `nx setup --skip-repo-update` (the user-facing upgrade path), and verifies family files synced + `nx version` matches HEAD + `nx doctor --strict` passes. Cheap relative to the platform matrix: ONE Nix install per run, package cache warms across iterations. Only user-scope state (`~/.config/nix-env/`, managed shell blocks, alias files) is wiped between iterations via `nix/uninstall.sh --env-only`; `/nix/store` and the per-user nix profile persist (those are validated by the matrix). Triggers: `workflow_dispatch` (with optional `from-version` and `floor-version` inputs) plus a weekly cron (Mondays 06:00 UTC). Default floor is `v1.5.0` (post-modular-split era) -- bump via the workflow input as the deployed install base ages forward. The walk extracted to a shared bash script so the same code runs in CI and locally; the workflow YAML is now ~30 lines of trigger + checkout + nix install + script invocation. `WALK_FLOOR` semver filter implemented via awk numeric comparison (`p[1]*1000000 + p[2]*1000 + p[3]`), version comparison strips `git describe`'s `-N-gSHA` suffix so non-tag HEADs don't trip the version-mismatch warning. Surfaces the "upgrade-supported floor" automatically -- the oldest version that still upgrades cleanly to HEAD.
- **`make test-upgrade-walk` Makefile target.** Local Docker reproduction of the CI walk, sharing `.github/scripts/upgrade_walk.sh` so there's no drift between "what CI runs" and "what we reproduce locally". Builds a minimal `.assets/docker/Dockerfile.upgrade-walk` (ubuntu + git + curl + nix install, ~150s one-time build), then `docker run`s the walk script with the repo bind-mounted read-only and cloned to a writable scratch dir inside the container. Default `WALK_FLOOR=v1.5.0` matches the workflow YAML; override via `make test-upgrade-walk WALK_FLOOR=v1.6.0` (tighter), `WALK_VERSIONS=v1.5.5` (single tag), or `TARGET_REF=feature/foo` (test against a non-HEAD ref). MITM cert handling reuses the existing `ENSURE_ROOT_CERT` / `CLEANUP_ROOT_CERT` machinery so the target works behind corporate proxies without configuration. Slow (~20+ min for the full walk), USER ONLY -- not part of `make test`.
- **Quality & Testing docs page restructured (`docs/standards.md`).** Top-down narrative: by-the-numbers → why these standards exist (backpressure framing, citing Eledath's "Levels of Agentic Engineering") → what we defend (the four invariants: bash 3.2 compat, scope consistency, idempotency, install provenance) → pre-commit hooks (split into custom + vendored subsections, both tables rewritten to lead with WHY rather than implementation specifics) → unit tests → CI pipelines (merged section: workflow overview table + integration matrix mermaid + cross-version upgrade walk + docker smoke tests) → Make as the unified entry point (new dedicated chapter covering the one-contract-four-consumers symmetry, tab completion across bash/zsh/pwsh, MITM proxy transparency, and the agentic-backpressure multiplier). Net change: -25 lines despite adding the new framing -- the merged CI section and dropped code dump trim more than the intro adds.

### Fixed

- **`nix/uninstall.sh --env-only` no longer breaks Nix.** Surfaced while building the cross-version upgrade walk locally in Docker: after one iteration's `--env-only` cleanup, the next iteration's `nix/setup.sh` aborted with `Nix is not installed`. Step 1i in `run_phase1` was unconditionally removing `~/.nix-profile` and `~/.local/state/nix` -- the `nix` binary still existed in `/nix/store`, but the user had no PATH entry and no profile state, so they couldn't invoke it. That contradicts `--env-only`'s documented intent ("Remove nix-env state only, keep Nix installed"). Removed step 1i; the equivalent cleanup already lives in `run_phase2` for the `--all` and interactive paths, where wiping `/nix/store` and the profile together is the desired behavior. Updated `Dockerfile.test-nix`'s post-uninstall checks to assert `~/.nix-profile`, `~/.local/state/nix`, and a working `nix --version` after `--env-only` so the regression can't sneak back.

## [1.6.3] - 2026-05-09

### Added

- **`man-db` in `nix/scopes/base.nix`.** Provides `man`, `apropos`, `whatis` at user scope, with `~/.nix-profile/share/man/` already on the default `MANPATH` so nix-installed packages' man pages are discoverable out of the box. Distro-installed `man-db` only sees `/usr/share/man/`, missing every nix package; rootless containers (Coder) and Mac users without Xcode CLT have no `man` at all. Single uniform answer across install paths. Picked `man-db` over `mandoc` for full `apropos` index support.

### Fixed

- **`/run/user/$DEF_UID/` intermittently missing on WSL boot, breaking fnm and other XDG_RUNTIME_DIR consumers.** Manifests as fnm failing with `Can't create the symlink for multishells at "/run/user/<uid>/fnm_multishells/..." No such file or directory` on a shell start, but only on some boots -- a distro can run for days without hitting it, then break on a fresh `wsl --terminate <distro>` cycle. Root cause: WSL's `wsl.exe` bash entry doesn't traverse the full PAM session stack, so `pam_systemd.so session` (which would tell `logind` to create the user runtime dir) doesn't fire on shell entry. The dir normally appears as a side effect of *other* PAM-session-using actions in the same WSL boot -- `sudo`, package installs, an SSH-into-WSL session -- so users only hit the bug when they happen to invoke fnm before any other PAM-session-firing command. Debian/Ubuntu mask this more reliably (pam_systemd in `common-session`, plus `wsl-pro-service` on Store-distributed Ubuntu creates the dir directly), but the underlying PAM-skip is the same on every distro. **Fix**: `Invoke-WslBaseSetup` (in `modules/utils-setup/Functions/wsl_phases.ps1`) now composes the `[boot] command` value in `/etc/wsl.conf` to prefix `command -v systemctl >/dev/null 2>&1 && systemctl start user-runtime-dir@$DEF_UID.service 2>/dev/null;` before the existing `autoexec.sh` invocation. `user-runtime-dir@.service` is a `Type=oneshot` systemd unit (creates `/run/user/<UID>` with proper perms via `systemd-user-runtime-dir`, then exits -- no persistent process), so this doesn't spawn a long-running `systemd --user` and doesn't interfere with WSL2's idle-shutdown timer (in contrast to `loginctl enable-linger`, which would). `$DEF_UID` is read from `$Check.def_uid` (already populated by `Invoke-WslDistroCheck` from `check_distro.sh`'s parse of `/etc/wsl-distribution.conf`'s `defaultUid`, falling back to `id -u`). Also dropped the `if (-not $Check.wsl_boot)` gate that previously skipped wsl.conf updates on existing installs -- the gate prevented existing distros from picking up the new prefix on `nix/setup.sh` re-run. Pester: retired the `'skips Set-WslConf when wsl_boot is true'` test in favor of two new tests (Set-WslConf always invoked; rendered command contains `systemctl start user-runtime-dir@<def_uid>.service` and the `command -v systemctl` guard). **Defense-in-depth**: shell-init self-heal across all three shells -- the `# :fnm` block in `.assets/lib/nx_profile.sh:_nx_render_nix_block` (renders into both `~/.bashrc` and `~/.zshrc`) and the `#region nix:fnm` in `.assets/config/pwsh_cfg/_aliases_nix.ps1:_NxProfileRegenerate` (renders into `CurrentUserAllHosts`) now check `XDG_RUNTIME_DIR` at shell start; if set but the dir doesn't exist, redirect to `/tmp/runtime-$(id -u)` (mode `0700`, matching logind's perms) before invoking `fnm env`. Covers rootless containers (Coder, etc.) where `logind` isn't available at all and the wsl.conf fix doesn't apply. Native Windows pwsh has `$env:XDG_RUNTIME_DIR` unset, so the inner block is skipped and `id -u` (Linux/macOS-only) never runs there.

## [1.6.2] - 2026-05-08

Output-visibility patch release. Five fixes triggered by real Coder + corporate-WSL friction: `nx upgrade`'s `nix flake update` rendered to a silent terminal (stderr suppressed), several setup-time installer commands ran fully muted (apt-get / dnf / pacman / zypper / conda / curl), PowerShell `kc`/`kn` lost tab completion under nix-managed installs, and `validate_docs_words` silently pruned vocabulary from new docs because the file wasn't tracked yet. Plus a new Benefits page in the docs site.

### Added

- **`docs/benefits.md`** (new, wired into mkdocs nav after Home). Promoted out of `enterprise.md`'s former "What broad adoption unlocks" chapter, which had outgrown the maturity-assessment context the rest of `enterprise.md` lives in. The new page covers the value pitch at three scales (individual, team, organizational) with concrete examples; `enterprise.md` keeps a 7-row summary table that links to the full treatment. Net effect: enterprise readers triaging fit see a quick adoption-impact summary in context; readers wanting the case-for-investment story have a dedicated page that doesn't compete with the maturity content.

### Fixed

- **PowerShell tab completion for `kn` and `kc` aliases.** The `aliases-kubectl` module already owns these aliases and points them at functions whose parameters carry `[ArgumentCompleter({ ArgK8sGetContexts @args })]` / `[ArgumentCompleter({ ArgK8sGetNamespaces @args })]` attributes, so completion is built in. Two unrelated bugs were silencing it on nix-managed setups:
  - `.assets/config/pwsh_cfg/_aliases_nix.ps1` was unconditionally setting `kc → kubectx` / `kn → kubens` whenever the nix-installed binaries existed (`Set-Alias -Name kc -Value kubectx`, etc.). Those aliases shadowed the module's function-backed `kc`/`kn`, leaving tab completion bound to the bare native binaries -- which have no PowerShell completer because kubectx/kubens upstream ship bash/zsh/fish completion only. Removed both `Set-Alias` lines so the module's aliases survive intact; the `kubecolor` alias right next to them stays because it doesn't conflict with anything in the module.
  - `modules/aliases-kubectl/Functions/helper.ps1:645` chose between `Set-KubensContextCurrentNamespace` (calls `kubens`) and the kubectl-only fallback `Set-KubectlContextCurrentNamespace` based on `Test-Path '/usr/bin/kubens'`. On nix-installed setups kubens lives at `~/.nix-profile/bin/kubens`, so the system-path check returned false and `kn` silently dropped the kubens-based UI even when kubens was on PATH. Replaced with `Get-Command kubens -CommandType Application -ErrorAction SilentlyContinue`, which finds kubens anywhere on PATH (system, nix profile, user-local).
- **`nx upgrade` and `nx setup --upgrade` hid the `nix flake` progress display.** Both call sites (`_nx_pkg_upgrade` in `.assets/lib/nx_pkg.sh` and `phase_nix_profile_update_flake` in `nix/lib/phases/nix_profile.sh`) routed the `nix flake lock` / `nix flake update` invocation's stderr to `/dev/null`. nix renders its live progress bar and per-path `copying path '/nix/store/...'` lines to stderr -- suppressing it left the user staring at a silent terminal during the network-bound part of the upgrade. The trailing `||` fallback message stays so failures still surface a friendly summary, but stderr now flows through during the success path too. The downstream `nix profile upgrade nix-env` was already unsuppressed; only the flake-update step was muted.
- **Audit + cleanup of stderr suppressions on user-facing setup commands.** Triggered by the `nx upgrade` blank-screen above plus the `gh login` device-code prompt being eaten in 1.6.1. Swept the codebase for `2>/dev/null` patterns on commands that emit visible progress / errors / prompts, and dropped the suppressors at: `nix profile remove nix-env` in `nix/uninstall.sh` (so the user sees what's being removed); `nix search nixpkgs` in `.assets/lib/nx_pkg.sh` (so first-run flake index downloads show progress); `dnf install` / `apt-get install` / `pacman -Sy` / `zypper in` in `.assets/provision/install_zsh.sh` (4 distro arms, all silently swallowing install output -- the `>&2 2>/dev/null` shape was a copy-paste bug across the arms); `apt-get install -y gh` in `.assets/provision/install_gh.sh`; `conda update --update-all` in `nix/configure/conda.sh` (long-running, was silent); `conda init --reverse` in `nix/configure/conda_remove.sh`; `curl -#Lko` in `download_file` in `.assets/lib/helpers.sh` (was hiding the `-#` progress bar). Capture-into-variable patterns (`gh auth token 2>/dev/null`, `fnm list 2>/dev/null | grep -q`, etc.) and intentional noise reduction (`apt-get -qq` in `install_base.sh` / `upgrade_system.sh`) were left alone -- those are deliberate. The `_io_run`-wrapped configure/remove scripts (`conda_remove.sh`, `nodejs_remove.sh`, `python_remove.sh`, `nodejs.sh`) all use the `printf "..."` (stdout) + `read </dev/tty` pattern for their `[y/N]` prompts, which works correctly through `_io_run` (only stderr is captured); only `gh.sh` / `git.sh` used the broken `read -rp` (stderr prompt) pattern, fixed in 1.6.1.
- **`validate_docs_words` silently pruned vocabulary from untracked docs.** The hook used `git ls-files -z` to enumerate Markdown sources, which lists tracked files only -- so a brand-new `docs/<page>.md` not yet `git add`ed contributed nothing to the scan, and any words used exclusively in that page got pruned from `project-words.txt` as "unused". Forced a friction-y "git add the doc, then add the words" dance every time a new page introduced new vocabulary. Switched to `git ls-files --cached --others --exclude-standard` so the working tree minus gitignored paths is scanned. CI behavior is unchanged (CI sees a fully-committed tree); locally, brand-new docs contribute their vocabulary on the first lint run.
- **`pyproject.toml`** The `native-tls` setting in the `[tool.uv]` is deprecated and will be removed in a future release. Updated to `system-certs` instead.

## [1.6.1] - 2026-05-06

### Added

- **Local cert overlay (`.assets/certs/`).** New gitignored directory for shipping corporate roots / on-prem proxy certs alongside the repo (typical for forks of envy-nx used inside a corporate WSL distro). Drop one or more `*.crt` files in there; `merge_local_certs` (in `.assets/lib/certs.sh`) appends each cert to `~/.config/certs/ca-custom.crt` during `phase_bootstrap_ensure_certs`, before `build_ca_bundle` runs so macOS picks them up into the rebuilt `ca-bundle.crt`. Dedup is by serial via PEM-block walk against existing bundle entries -- the same dir merged twice is a no-op, and a cert added by `cert_intercept` then by the merge results in one entry. WSL pre-step `wsl/wsl_certs_add.ps1` was extended to read the same `.assets/certs/` directory (gated on existence) and writes the same headers + serial format, so running both paths in the WSL flow leaves no duplicates either. New `tests/bats/test_merge_local_certs.bats` (7 tests) covers the empty-dir, missing-dir, append, dedup, partial-merge, and unreadable-file paths against EC test certs generated at setup time. ARCHITECTURE.md S3g documents the workflow + the serial-format note below.

### Changed

- **MITM-proxy interception line is informational, not a warning** (`nix/lib/phases/nix_profile.sh`). Earlier message `SSL verification failed - MITM proxy detected, intercepting certificates...` was emitted via `warn` (yellow) and read to several users as "setup is broken" -- exactly the opposite of what was happening (we successfully detected a corporate proxy and were about to import its cert so subsequent nix calls would work). New message: `corporate TLS proxy detected on <url> - importing its certificates into ~/.config/certs/ca-custom.crt so nix-built tools can connect (this is expected on corporate networks)`, emitted via `info` (cyan). The follow-up "non-cert TLS failure" message stays a `warn` -- in that branch we genuinely couldn't tell why the probe failed and the user may need to act.
- **Pwsh wrapper consolidated and made system-pwsh-aware.** The two byte-identical `_io_pwsh_nop` (in `nix/lib/io.sh`) and `_pwsh_nop` (in `.assets/setup/setup_common.sh`) wrappers were folded into a single `_io_pwsh_nop` in `.assets/lib/helpers.sh`. helpers.sh is sourced by both contexts: as a library by `nix/setup.sh` (so all phase functions see the wrapper) and explicitly by `setup_common.sh` (which runs out-of-process and so cannot inherit io.sh's symbols). The duplicate definitions diverged at zero cost previously but were a latent maintenance trap - any future change to the LD_LIBRARY_PATH handling had to be applied in two places and verified by two test arms.
- **`_io_pwsh_nop` now resolution-aware.** Previously hard-coded `$HOME/.nix-profile/bin/pwsh` regardless of whether nix-built pwsh existed; on systems where pwsh is system-installed (Coder rootless containers, distros that ship `powershell-lts` natively), `phase_profiles_pwsh` would log `pwsh setup failed` and the post-install copilot/module step would print `/home/<user>/.nix-profile/bin/pwsh: No such file or directory`. Resolution order is now: (1) `~/.nix-profile/bin/pwsh` if executable → use it with `LD_LIBRARY_PATH = $null` injected (the original nix-pwsh path, untouched by this change); (2) `command -v pwsh` if found → use as-is, skip the LD_LIBRARY_PATH dance (system pwsh has no nix-store indirection so the workaround is unnecessary); (3) neither → return 1 with `pwsh not found (no ~/.nix-profile/bin/pwsh and not on PATH)`. Existing `command -v pwsh` gates in `phase_profiles_pwsh` and `setup_common.sh` are unchanged - they correctly skip the whole block when no pwsh is installed.
- **ARCHITECTURE.md §5 documents the wrapper invariant.** New "Pwsh invocation goes through `_io_pwsh_nop`" entry covers: the LD_LIBRARY_PATH leak source, the system-pwsh fallback, the forbidden `share/powershell/pwsh` (unwrapped) variant, and the existing `nix/setup.sh` PATH strip that defends against pwsh-parent shells. The constraint was previously only in inline comments + frozen-in-time CHANGELOG 1.2.0 notes - now it's in the load-bearing-decisions list where every contributor will see it before adding a new pwsh call site.
- **Test consolidation in `tests/bats/test_pwsh_nop.bats`.** The `_pwsh_nop` test arm (which sed-extracted the function out of `setup_common.sh`) is gone - there's only one wrapper now. Three new tests cover the system-pwsh fallback (called when `~/.nix-profile/bin/pwsh` missing, no LD_LIBRARY_PATH prefix in the rendered command, returns 1 with a clear error when no pwsh exists at all). One new test verifies `setup_common.sh` actually sources `helpers.sh` (regression guard against accidental removal of the source line). Suite goes from 6 → 10 tests.

### Fixed

- **Audit + cleanup of stderr suppressions on user-facing commands.** Triggered by the `gh login` device-code prompt being eaten and the `nx upgrade` flake-update progress being silent. Swept the codebase for `2>/dev/null` patterns on commands that emit visible progress / errors / prompts, and dropped the suppressors at: `nix profile remove nix-env` in `nix/uninstall.sh` (so the user sees what's being removed); `nix search nixpkgs` in `.assets/lib/nx_pkg.sh` (so first-run flake index downloads show progress); `dnf install` / `apt-get install` / `pacman -Sy` / `zypper in` in `.assets/provision/install_zsh.sh` (4 distro arms, all silently swallowing install output); `apt-get install -y gh` in `.assets/provision/install_gh.sh`; `conda update` in `nix/configure/conda.sh` (long-running, was silent); `conda init --reverse` in `nix/configure/conda_remove.sh`; `curl -#Lko` in `download_file` in `.assets/lib/helpers.sh` (was hiding the `-#` progress bar). Capture-into-variable patterns (`gh auth token 2>/dev/null`, `fnm list 2>/dev/null | grep -q`, etc.) and intentional noise reduction (`apt-get -qq` in `install_base.sh` / `upgrade_system.sh`) were left alone -- those are deliberate. The `_io_run`-wrapped configure/remove scripts (`conda_remove.sh`, `nodejs_remove.sh`, `python_remove.sh`, `nodejs.sh`) all use the `printf "..."` (stdout) + `read </dev/tty` pattern for their `[y/N]` prompts, which works correctly through `_io_run` (only stderr is captured); only `gh.sh` / `git.sh` used the broken `read -rp` (stderr prompt) pattern, fixed previously in this release.
- **`nx upgrade` and `nx setup --upgrade` hid the `nix flake` progress display.** Both call sites (`_nx_pkg_upgrade` in `.assets/lib/nx_pkg.sh` and `phase_nix_profile_update_flake` in `nix/lib/phases/nix_profile.sh`) routed the `nix flake lock` / `nix flake update` invocation's stderr to `/dev/null`. nix renders its live progress bar and per-path `copying path '/nix/store/...'` lines to stderr -- suppressing it left the user staring at a silent terminal during the network-bound part of the upgrade. The trailing `||` fallback message stays so failures still surface a friendly summary, but stderr now flows through during the success path too. The downstream `nix profile upgrade nix-env` was already unsuppressed; only the flake-update step was muted.
- **`nx setup` re-realized the buildEnv on every run on single-user nix.** Symptom: each `nx setup` invocation creates a new profile generation, GC reclaims the previous one (~175 MiB churn per run), `nix profile upgrade` reports `upgrading from path:...?lastModified=A to path:...?lastModified=B` even when the user changed nothing. Confirmed on Coder (single-user nix, no daemon) where back-to-back `nx setup` runs both took ~25s and freed exactly 175.9 MiB through gc each time, with `narHash` of the path:flake stable but `lastModified` advancing every run. Three independent writers were stamping `~/.config/nix-env/` mtimes without content changes, advancing `path:flake.lastModified` and triggering `nix profile upgrade` to re-realize the buildEnv into a new generation (same store paths logically -- just a wrapper derivation that depends on the lastModified-laden flake URL). On daemon-mode nix (typical WSL setup) this is masked by the daemon's smarter "already-installed" handling; on single-user nix it surfaces fully. Three-part fix:
  - `install_atomic` (`.assets/lib/helpers.sh`): now compares the rendered temp file against the destination via `cmp -s` and skips the `mv -f` rename when content is identical, preserving the destination's mtime. Without this, every synced lib file (`nx.sh`, `nx_doctor.sh`, `helpers.sh`, ...) bumps its dst mtime to whatever the source mtime happens to be on every setup.
  - `phase_scopes_write_config` (`nix/lib/phases/scopes.sh`): switched from unconditional `cat > $CONFIG_NIX <<EOF` to write-temp + `cmp -s` + atomic rename. Same content-aware semantics. Even when the scope set hasn't changed and `config.nix` ends up byte-identical, mtime is preserved.
  - `phase_nix_profile_apply` (`nix/lib/phases/nix_profile.sh`): defense-in-depth -- caches the flake's last-applied `narHash` in `~/.config/dev-env/last-applied-narhash` (intentionally outside `ENV_DIR` so writing it doesn't itself bump the path:flake's lastModified) and skips `nix profile upgrade nix-env` when the current flake's narHash matches AND `--upgrade` wasn't passed. When narHash can't be computed (jq missing, `nix flake metadata` failed) the skip is bypassed so behavior degrades gracefully to "upgrade always". Two new tests cover the skip path and the `--upgrade`-overrides-skip path.
- **`gh auth login` device-code prompt invisible during `phase_configure_gh`.** Both `nix/configure/gh.sh` and `nix/configure/git.sh` were wrapped in `_io_run`, which captures stderr to a tempfile and replays it only on failure. `gh auth login -w` writes its device-code line (`! First copy your one-time code: XXXX-XXXX`) to stderr; `bash read -rp` does the same. Result: user saw the three stdout questions, the browser opened to the device-auth URL, but the code itself never appeared on screen -- and stdin stayed wired to the terminal, so the user was left typing blind. Both calls now invoke the script directly. Other `_io_run` callers (per-scope configure scripts) stay wrapped -- they're non-interactive by design and benefit from the structured failure replay.
- **Cross-run dedup in `cert_intercept` and `merge_local_certs`.** Both serial-extraction code paths used `openssl storeutl -noout -text -certs <bundle>` as a fast path with a PEM-block-walk fallback. The fast path silently emits `<decimal> (0x<lowercase-hex>)` per cert, while every other code path (the WSL fork's `ConvertTo-PEM` headers, `cert_intercept`'s own per-cert append, `merge_local_certs`' per-source-cert extraction) uses `openssl x509 -serial`'s uppercase-hex format. Substring dedup against the storeutl format never matched, so any second invocation re-appended every cert. Surfaced when `merge_local_certs` ran against a real ca-custom.crt populated by `wsl_certs_add.ps1`: the PG Root CA cert (serial `59F7D8B4`) ended up in the bundle twice. Both functions now use the PEM-block walk exclusively (the fallback became the only path), keeping serial format normalized end-to-end. The fast path was the load-bearing one for cross-run idempotency, but it was structurally wrong from day one.

## [1.6.0] - 2026-05-05

Node.js runtime management + nx CLI improvements release. The headline change: the `nodejs` scope now installs `fnm` (Fast Node Manager) instead of `nodejs` from nixpkgs, mirroring the `python` scope's pattern of nix installing the *manager* (uv) rather than the runtime. Prompted by `npm install -g <pkg>` failing with `EACCES: permission denied, mkdir '/nix/store/...'` because nixpkgs `nodejs` lives in the read-only Nix store. Two wins beyond unblocking global installs: per-project `.nvmrc` / `.node-version` switching now works (fnm reads them on `cd`), and the Node version is no longer pinned to whatever nixpkgs ships. A post-install hook bootstraps LTS automatically on first run; a removal hook mirrors the conda pattern. The `nx doctor` audit gains a `%`-marker convention so `terraform`, `node`, and `npm` (and other manager-installed runtimes) are visible to `scope_binaries` while correctly skipped by the strict `~/.nix-profile/bin/` check. CLI improvements alongside: `nx setup --remove <TAB>` now completes installed scopes; `nx scope add <name>` rejects collisions with managed scope names; `python` finally has a removal hook; setup gains a one-line provenance banner showing branch + version; PowerShell auto-installs `posh-git` at user scope.

### Added

- `# bins:` `%` marker convention in scope `.nix` files (`.assets/lib/nx_doctor.sh:_check_scope_binaries` + `_check_scope_bins_in_profile`): a trailing `%` on a bin name (e.g. `# bins: fnm node% npm%`) declares "this binary is reachable on PATH but lives outside `~/.nix-profile/bin/` because a manager hook installs it elsewhere". `scope_binaries` strips the marker and still verifies via `command -v` (catches missing binary regardless of where it lives); `scope_bins_in_profile` skips marked entries (avoids false-positive FAILs for manager-installed runtimes). Three-tier convention now: unmarked = strict (both checks), `%`-marked = loose (PATH only), `(external-installer)` sentinel = skip both. The `%` token has no shell-meta meaning, so it survives the existing unquoted `for _bin in $_bins` parser without glob-expansion concerns.
- `nix/configure/nodejs.sh` (new): post-install hook for the `nodejs` scope. Installs Node LTS via `fnm install --lts` only if `lts-latest` is not already present (gated on `fnm list` to avoid a network round-trip on every `nx upgrade`), then unconditionally `fnm default lts-latest` to self-heal the default symlink. Also: pins `npm config set cafile $HOME/.config/certs/ca-bundle.crt` when the bundle exists (belt-and-suspenders complement to `NODE_EXTRA_CA_CERTS` for shells that don't source the managed block - CI runners, IDE-spawned subshells, headless `bash -c` invocations); detects a stale `prefix=` setting in `~/.npmrc` left over from previous system-node setups (a common `npm install -g` EACCES workaround that breaks fnm's PATH model) and either auto-clears it under `--unattended` or prompts `[y/N]` interactively (default no), with non-tty stdin auto-skipping the prompt. Cheap and idempotent on rerun.
- `nix/configure/nodejs_remove.sh` (new): cleanup hook for `nx scope remove nodejs`. Mirrors `conda_remove.sh` exactly - enumerates installed Node versions, prompts `[y/N]` (suppressed under `--unattended`, auto-skipped when stdin isn't a tty per the `check-no-tty-read` convention), then `rm -rf "$HOME/.local/share/fnm"`. The `# :fnm` shell-init block self-strips on the next `nx profile regenerate` because it's gated on `~/.nix-profile/bin/fnm` existing.
- `nix/configure/python_remove.sh` (new): cleanup hook for `nx scope remove python`. Mirrors `conda_remove.sh` and `nodejs_remove.sh` exactly - enumerates uv-managed state across `$UV_CACHE_DIR` (default `~/.cache/uv`), `$UV_TOOL_DIR` (default `~/.local/share/uv/tools`), `$UV_PYTHON_INSTALL_DIR` (default `~/.local/share/uv/python`), prompts `[y/N]` (suppressed under `--unattended`, auto-skipped when stdin isn't a tty), then deletes only the dirs that exist. Project-local `.venv/` directories are explicitly out of scope. Wired into `phase_scopes_apply_removes` next to the conda/nodejs arms. New `tests/bats/test_python_remove.bats` covers no-op, partial-state, enumeration, prompt-skip, and all three env-var overrides (9 tests).
- `# :fnm` block in the bash/zsh managed block (`.assets/lib/nx_profile.sh:_nx_render_nix_block`): emits `eval "$(fnm env --use-on-cd --shell <shell>)"`, gated on `~/.nix-profile/bin/fnm` existing. Wires node/npm onto PATH and activates per-directory version switching on `cd`.
- `#region nix:fnm` in the PowerShell profile (`.assets/config/pwsh_cfg/_aliases_nix.ps1:_NxProfileRegenerate`): pipes `fnm env --use-on-cd --shell power-shell` through `Out-String | Invoke-Expression`. Same gating, same behavior. Added to the `_NxProfileUninstall` cleanup list so `nx profile uninstall` strips it.
- `nx setup --remove <TAB>` now completes from currently-installed scopes (read from `~/.config/nix-env/config.nix` + `local_*.nix` overlays), not just static flag names. The surface JSON already declared `value_completer: all_scopes` for `--remove`; `tests/hooks/gen_nx_completions.py` was extended to honor `value_completer` on verb-level flags (it previously only consumed the field for subcommand flags). Same fix unblocks `nx setup --omp-theme <TAB>` and `nx setup --starship-theme <TAB>` (theme-name completion). Covers bash, zsh, and PowerShell. New `tests/bats/test_completions.bats` suite (7 tests) guards the dispatch.
- `nx scope add <name>` now hard-rejects names that collide with managed scopes (entries in `.assets/lib/scopes.json:valid_scopes`). Prevents the silent-shadow bug where `nx scope add python` created `~/.config/nix-env/local/scopes/python.nix` + `local_python` in `config.nix`, leaving the canonical `nix/scopes/python.nix` competing with the overlay on the next setup. Implementation in `.assets/lib/nx_scope.sh`'s `add | create` arm uses `jq -e --arg n "$name" '.valid_scopes | index($n)'` against `scopes.json` (resolved via `_nx_find_lib`). Hyphen-normalized names (`k8s-base` → `k8s_base`) are validated post-normalization. Three new tests in `test_overlay.bats` cover collision rejection, hyphenated collision rejection, and selectivity (non-managed names still succeed).
- `phase_bootstrap_sync_env_dir` (`nix/lib/phases/bootstrap.sh`) now copies `.assets/lib/scopes.json` into `~/.config/nix-env/` so nx commands can resolve the canonical valid_scopes list at runtime via `_nx_find_lib scopes.json`. Required by the new `nx scope add` validation; small enough that a plain `cp` on every setup is cheap.
- `phase_bootstrap_print_banner` (new, `nix/lib/phases/bootstrap.sh`): one-line provenance banner at the start of `nix/setup.sh` showing `Running setup from <path> (<branch> [<NIX_ENV_VERSION>])`. Format mirrors what `nx_lifecycle.sh:_nx_lifecycle_setup` previously printed when launching setup from the nx CLI; the version field is appended so it matches `nx version` output. The legacy magenta `>> Running setup from ...` print in `_nx_lifecycle_setup` was removed to avoid duplication. Falls back to `(<version>)` (no branch parens) on tarball installs where SCRIPT_ROOT isn't a git work tree. Always prints (no `--quiet-summary` gate). Two new tests in `test_nix_setup.bats` cover the git-repo and non-git-tree branches.
- `posh-git` PowerShell module is now auto-installed at user scope on first setup (`.assets/setup/setup_profile_user.ps1`). Mirrors the existing `PSReadLine` install loop: gated on `git` being available + `posh-git` not already installed, retries up to 5x for transient PSGallery hiccups. `Install-PSResource` defaults to `CurrentUser` scope. No `Import-Module posh-git` added to the profile - left as opt-in since users with oh-my-posh / starship may not want posh-git's prompt augmentation.
- Three regression tests in `tests/bats/test_nx_doctor.bats` covering the `%` semantics: (1) `scope_binaries` strips `%` and uses `command -v`; (2) `scope_bins_in_profile` skips `%`-marked entries; (3) a `%`-marked bin missing from PATH WARNs in `scope_binaries` while `scope_bins_in_profile` still PASSes - so manager-hook-never-ran is still caught.
- Two regression tests in `test_nx_doctor.bats` for the fnm-scope shape: (1) both binary audits PASS for `# bins: fnm node% npm%` when fnm is in `~/.nix-profile/bin/`, and node/npm are correctly NOT reported as missing; (2) `scope_bins_in_profile` FAILs with `nodejs/fnm` when fnm has been nuked from the profile - guards against silent breakage.
- Agent guardrail in `.claude/CLAUDE.md`: explicit rule that agents must not run `make test-nix` or `make test` (Docker smoke tests; slow; user runs on demand). Agent verification stops at `make lint` + `make test-unit` + scoped bats.

### Changed

- `nix/scopes/nodejs.nix`: replaced `nodejs` with `fnm`. `# bins:` is `fnm node% npm%` - lists `fnm` strictly (the manager that lives in `~/.nix-profile/bin/`) plus `node%` / `npm%` loosely (the runtime that lives under `~/.local/share/fnm/node-versions/<v>/`, audited via `command -v` only). Mirrors `python.nix`'s `# bins: uv prek` shape with the new `%` marker. Visible effect for users with the existing `nodejs` scope: after `nix/setup.sh --upgrade`, `which node` resolves to `~/.local/share/fnm/...` instead of `~/.nix-profile/bin/node`; `npm install -g <pkg>` now succeeds.
- `nix/scopes/terraform.nix`: `# bins:` reshaped from `terraform tfswitch tflint` (which always FAILed `scope_bins_in_profile` with `terraform/terraform` because terraform lives under `~/.local/bin/`, never `~/.nix-profile/bin/`) to `tfswitch tflint terraform%`. Now `tfswitch` and `tflint` are audited strictly (manager binaries from nix), terraform is audited loosely (downloaded by `tfswitch --bin ~/.local/bin/terraform --latest`).
- `nix/lib/phases/configure.sh:phase_configure_per_scope`: dispatches a new `nodejs)` arm to `nix/configure/nodejs.sh` (next to `conda)`), forwarding `${unattended:-false}` so the new stale-prefix guard can honor `--unattended`.
- `nix/lib/phases/scopes.sh:phase_scopes_apply_removes`: dispatches new `nodejs)` and `python)` arms (next to `conda)`), forwarding `${unattended:-false}`.
- `_nx_lifecycle_setup` (`.assets/lib/nx_lifecycle.sh`): dropped the magenta `>> Running setup from <path> (<branch>)` print that ran before `exec`-ing `nix/setup.sh`. The new `phase_bootstrap_print_banner` in setup.sh prints the same line in cyan with the version appended, so the wrapper print became a duplicate. Users now see one provenance line instead of two.
- `_check_cert_bundle` (`.assets/lib/nx_doctor.sh`): removed the redundant `echo |` prefix on the `openssl s_client` probe. The `</dev/null` redirect on the same line already feeds empty stdin; the orphan `echo` write produced a "write error: Broken pipe" line in CI logs. Cosmetic - probe behavior unchanged.

## [1.5.5] - 2026-05-04

Cert-flow correctness release. Three independent silent-failure modes in `phase_nix_profile_mitm_probe` conspired to skip `cert_intercept` on macOS-with-Keychain-MITM and Debian-WSL-with-`update-ca-certificates`, leaving `~/.config/certs/ca-custom.crt` missing and `NODE_EXTRA_CA_CERTS` unset for downstream Node-based pre-commit hooks (pyright via nodeenv, markdownlint, cspell). (1) The probe was gated on `ca-bundle.crt` existence, but the macOS Keychain dump always produces that file regardless of MITM. (2) System curl trusted MITM via the platform default cert store, and `curl --cacert <Mozilla-bundle>` only worked on Ubuntu - macOS Secure Transport silently ignores `--cacert`, Debian curl is additive with `SSL_CERT_FILE`. Replaced with `openssl s_client -CAfile` (same code path on every platform). (3) `cert_intercept` returned exit code 1 in the no-skips case (trailing `[ test ] && cmd` pattern), killing setup under `set -e` immediately AFTER a successful intercept. Plus a new bootstrap phase that builds `ca-bundle.crt` and self-heals stale cert env vars before any nix/git network call, so users who delete `ca-bundle.crt` to force a refresh don't hit opaque nix failures during bootstrap.

### Fixed

- `phase_nix_profile_mitm_probe` (`nix/lib/phases/nix_profile.sh`) and `build_ca_bundle` (`.assets/lib/certs.sh`): the MITM probe was gated on `ca-bundle.crt` existence, and `build_ca_bundle` short-circuited if the bundle was already present. On macOS where the Keychain dump produces `ca-bundle.crt` even without MITM (and when MITM certs are admin-installed in the Keychain, the dump *includes* them), an existing bundle silently skipped the entire probe → `cert_intercept` never ran → `~/.config/certs/ca-custom.crt` stayed missing → the Makefile's `NODE_EXTRA_CA_CERTS := $(wildcard ...)` evaluated empty and Node-based pre-commit hooks (pyright via nodeenv, etc.) failed with `SELF_SIGNED_CERT_IN_CHAIN`. Reframed the two files as independent: `ca-bundle.crt` is now (re)built on every setup run regardless of MITM state (cheap symlink on Linux, atomic Keychain dump on macOS), and the probe is gated on `ca-custom.crt` (the cause) instead of `ca-bundle.crt` (the derivative). On MITM detection, `build_ca_bundle` runs a second time to merge the freshly intercepted `ca-custom.crt` into the macOS bundle.
- `phase_nix_profile_mitm_probe` strict probe (`nix/lib/phases/nix_profile.sh` + `_io_curl_probe_pinned` in `nix/lib/io.sh`) and `_check_cert_bundle` doctor probe (`.assets/lib/nx_doctor.sh`): the probe used system curl (nix curl is not installed by `base.nix`), which silently trusted MITM in two distinct ways: (a) on Linux/WSL, system curl trusts `/etc/ssl/certs/ca-certificates.crt` - which already contains the MITM cert because `wsl_certs_add.ps1` imported it via `update-ca-certificates`; (b) on macOS, system curl uses Apple's Secure Transport TLS backend which silently *ignores* `--cacert` and always consults the Keychain (which holds admin-installed MITM). A `curl --cacert <nix-mozilla-bundle>` attempt also failed: macOS Secure Transport ignored it entirely, and on Debian curl/OpenSSL is ADDITIVE with `--cacert` and `SSL_CERT_FILE` - both files load into the trust store, so the env-block-exported `SSL_CERT_FILE=ca-bundle.crt` (which symlinks the system store) re-added the MITM cert and the probe passed. Replaced curl entirely with `openssl s_client -CAfile <nix-mozilla-bundle> -verify_return_error`: same code path on every platform, ignores `SSL_CERT_FILE`/`SSL_CERT_DIR` when `-CAfile` is given, no Secure Transport quirk. `openssl` is already a hard dependency (in `base.nix`, used by `cert_intercept` itself).
- `cert_intercept` (`.assets/config/shell_cfg/functions.sh`): function ended with `[ $skip_count -gt 0 ] && printf ...`, leaving the test's exit code as the function's return value when no skips occurred (the common first-run case where `cert_intercept` extracts certs into a fresh `ca-custom.crt`). Caller `phase_nix_profile_mitm_probe` runs under `set -e` in `nix/setup.sh`, so the stray return-1 silently killed the whole setup at the `nix-profile` phase immediately AFTER the successful intercept - users saw "added N certificate(s)" then "Setup failed at phase 'nix-profile'". Replaced the `&&` with `if/fi` so the function always returns 0. Added a regression test in `tests/bats/test_functions.bats` (the previous bats coverage stubbed `cert_intercept` with `touch` which always returns 0, hiding the bug).
- `phase_bootstrap_ensure_certs` (new, `nix/lib/phases/bootstrap.sh`): builds `ca-bundle.crt` and self-heals stale cert env vars BEFORE any nix or git network call. Without this, a user who deletes `~/.config/certs/ca-bundle.crt` (or whose previous run left a stale path in `NIX_SSL_CERT_FILE` / git `http.sslCAInfo`) hits opaque failures during `phase_bootstrap_install_jq` because the inherited env var points at a missing file and nix's OpenSSL aborts before any of our error handlers print a message. The new phase runs after `resolve_paths` and before `detect_nix`/`verify_store`/`install_jq`. It also unsets `NIX_SSL_CERT_FILE`/`SSL_CERT_FILE` for the current run if `build_ca_bundle` couldn't (re)create the file (e.g., unsupported Linux distro without `/etc/ssl/certs`), so nix tools fall back to their bundled cacert instead of aborting.
- `_check_cert_bundle` (`.assets/lib/nx_doctor.sh`): added a network probe for the inverse-mismatch state (`ca-bundle.crt` present, `ca-custom.crt` missing, MITM still detected). Previously `nx doctor` returned PASS for this broken configuration. New check: when `ca-custom.crt` is absent, run a Mozilla-pinned probe via `openssl s_client -CAfile <nix-mozilla-bundle> -verify_return_error`; if it fails AND a `-k` retry succeeds, FAIL with a remediation pointing to `nix/setup.sh`. Skipped under `NX_DOCTOR_SKIP_NETWORK=1` (used in tests) and when nix's cacert bundle is unavailable.

## [1.5.4] - 2026-05-04

Resilience release. Three fixes triggered by a real cross-major upgrade failure (a 1.3.x install ran `nx self update` against the 1.5.x repo and ended up half-synced - old `_nx_self_sync` knew only about the pre-1.4.0 file list, so the new `nx.sh` it just installed couldn't find `nx_pkg.sh` / `nx_scope.sh` / `nx_profile.sh` / `nx_lifecycle.sh`). Now: `_nx_self_sync` delegates to `nix/setup.sh --skip-repo-update` so the **latest** `phase_bootstrap_sync_env_dir` always determines the file list (cross-major safe by construction); `nx.sh` self-heals on missing family files with a concrete recovery instruction instead of cryptic `command not found` errors; `nx version` under zsh stopped erroring with `read-only variable: status` (renamed `local status` → `local ir_status` because `$status` is a zsh special read-only variable). Plus a new `check-zsh-compat` lint rule for the broader class - the existing zsh smoke test missed the bug because it ran without `install.json` and hit the early-return path before the broken `local` declaration.

### Added

- `check-zsh-compat` hook: new rule flagging `local` declarations of zsh's special read-only variables (`status`, `pipestatus`, `LINENO`, `lineno`, `argv`). Using one of these as a local name errors at runtime under zsh with `read-only variable: <name>` because zsh refuses to shadow the special. The previous test for `_nx_lifecycle_version` under zsh ran in an environment without `install.json` and exited via the early-return path, never reaching the `local status=...` declaration that breaks - this static rule catches the same class of issue at lint time without needing the runtime smoke to find it.

### Changed

- `_nx_self_sync` (`.assets/lib/nx_lifecycle.sh`) now delegates to `bash <repo>/nix/setup.sh --skip-repo-update` instead of doing its own file copy with a hardcoded list. The previous design baked the file list into the user's installed `nx_lifecycle.sh` - on a cross-major upgrade, the OLD installed sync function knew nothing about lib files added since (e.g. 1.3.x → 1.5.x added `nx_pkg.sh` / `nx_scope.sh` / `nx_profile.sh` / `nx_lifecycle.sh`), so `nx self update` left the install half-synced and the new `nx.sh` couldn't load (`nx: family file nx_pkg.sh not found`). Delegating to setup.sh guarantees the *latest* `phase_bootstrap_sync_env_dir` determines the file list, so the upgrade chain stays in lockstep with whatever the repo's current code says it should be. `_nx_self_dispatch update` no longer prints the now-redundant "Run nx setup for a full environment update" follow-up since `_nx_self_sync` itself runs the full setup pipeline.

### Fixed

- `_nx_lifecycle_version` (`.assets/lib/nx_lifecycle.sh`): `nx version` errored under zsh with `read-only variable: status` whenever `install.json` was present. `$status` is a zsh special read-only variable (the exit code of the last command, equivalent to bash's `$?`), and `local status=...` errors with `read-only variable: status` because zsh can't shadow the special. Renamed the local to `ir_status`. The bug shipped in 1.5.x because the existing `nx_main version works under zsh` smoke test ran without `install.json` and hit the early-return path before reaching the broken `local` declaration; added a second smoke test that pre-seeds `install.json` so the full happy-path runs under zsh, and added a static `check-zsh-compat` rule (see Added) to catch the class of issue at lint time.
- `nx.sh` family-file source loop now self-heals on missing files. If `nx_pkg.sh` / `nx_scope.sh` / `nx_profile.sh` / `nx_lifecycle.sh` are absent (the broken-mid-upgrade state described above), the loop prints a concrete recovery instruction (`bash <repo_path>/nix/setup.sh`, looked up from `install.json:repo_path`, or a generic clone-and-setup fallback when the repo path is unknown) and replaces `nx_main` with a stub that surfaces the same message on every subsequent `nx` invocation. Previously the loop printed `nx: family file X not found` and continued, leaving the user with cryptic `command not found: _nx_<family>_<verb>` errors on the actual command. Now the user sees exactly what to run.

## [1.5.3] - 2026-05-03

Hot-fix release on top of 1.5.2 with three production fixes around `wsl.exe` invocation through `Invoke-WslExe`, two doc-rendering bugs, and release-tooling polish. The headline item is the `Process.Start` `WorkingDirectory` fix - relative paths passed to `wsl.exe` (`nix/setup.sh`, `.assets/fix/fix_no_file.sh`, ...) were resolving against the .NET CWD inherited at PowerShell startup rather than `$PWD`, silently breaking the install pipeline from any directory other than the launch dir. The test-mode `$LASTEXITCODE` fallback fix (a continuation of the 1.5.2 modularization) cleans up misleading `nix/setup.sh failed` lines on every CI run. `make release` no longer builds a local tarball (the release workflow already does it on tag push), and `build_release.sh` is now portable across Linux and macOS.

### Changed

- **`make release` (`Makefile`)**: no longer builds a local tarball before tagging. The `release.yml` workflow already builds, signs (cosign keyless via OIDC), and publishes the tarball + SBOM + checksums on tag push, so the local build was duplicate work that produced artifacts in `dist/` nothing consumed. `make release` is now validation (branch=main, clean worktree, in sync with `origin/main`, version not already tagged) → confirm → `git tag` → `git push`. Help string updated accordingly.

### Fixed

- `Invoke-WslExe` (`modules/utils-setup/Functions/wsl_common.ps1`): `Process.Start` now sets `WorkingDirectory = $PWD.Path` explicitly. PowerShell and .NET maintain separate CWD state - `Set-Location` updates `$PWD` but not `[System.IO.Directory]::GetCurrentDirectory()`, which `Process.Start` inherits. Without this, all relative paths passed to `wsl.exe` (e.g. `nix/setup.sh`, `.assets/fix/fix_no_file.sh`) resolved against the .NET CWD from PS startup, silently targeting the wrong directory and producing `execvpe(...) failed: No such file or directory` errors.
- `docs/standards.md`: fixed two rendering bugs that truncated the Quality & Testing page mid-content. Mermaid node labels used literal newlines inside `["..."]` (invalid syntax - replaced with `<br/>`); a `</dev/tty` pattern in a table cell was misread by Python-Markdown's HTML preprocessor as a raw closing tag, silently dropping all subsequent table rows and sections.
- `Invoke-WslExe` (`modules/utils-setup/Functions/wsl_common.ps1`): test-mode fallback now resets `$global:LASTEXITCODE = 0` before invoking the mocked `wsl.exe` call. Without this, a leftover non-zero exit code from a prior real external command made `$LASTEXITCODE`-based failure checks downstream (most visibly `Install-WslScopes` after the `nix/setup.sh` call) spuriously log `<command> failed` during integration tests. Pester assertions still passed (they check call sequence, not exit codes), so the pipeline reported success - but the CI log was littered with misleading `ERROR ... nix/setup.sh failed` and `<< Failed to set up the Ubuntu WSL distro >>` lines on every run. Mocks that want to simulate failure can set `$global:LASTEXITCODE` themselves to override the default.
- `.assets/tools/build_release.sh`: checksum step now prefers `sha256sum` (coreutils, present on every Linux distro by default) and falls back to `shasum -a 256` (Perl-based, present on macOS by default). The previous hardcoded `shasum` invocation broke on Linux hosts without Perl's `Digest::SHA` script on `PATH` (most notably the user-scope WSL+Nix path used by `make release`, where `shasum` is not part of the base scope). Output format is identical between the two tools, so consumers verifying `CHECKSUMS.sha256` are unaffected.

## [1.5.2] - 2026-05-03

Modularizes `wsl/wsl_setup.ps1` (670 lines, deeply nested begin/process/clean blocks with 25+ inline `wsl.exe` calls) into 16 named, unit-testable phase functions on the existing `modules/utils-setup` PowerShell module. The orchestrator collapses to ~330 lines of named function calls; the new module surface is reusable from future WSL helper scripts. Behavior byte-identical at the production level. Manual Windows + WSL smoke-testing surfaced four real regressions the Pester suite couldn't reach (output-stream pollution, UTF-16 garble, broken `nix` progress bar, macOS Pester race) - all fixed in this release via a new `Invoke-WslExe` helper built on `[System.Diagnostics.Process]::Start` with inherited stdio. Three rounds of Copilot review folded in: silent error catches now log, restart-required signaling uses `FullyQualifiedErrorId` instead of brittle message matching, git config resists single-quote injection. The `-WebDownload` switch added to `wsl/wsl_setup.ps1` in 1.5.1 is now also propagated through `wsl/wsl_install.ps1`. Vendored ps-modules functions (`do-common`, `do-linux`, `aliases-kubectl`, `utils-install`) refreshed from upstream.

### Added

- `wsl/wsl_install.ps1`: new `-WebDownload` switch, forwarded to the `wsl/wsl_setup.ps1` invocation as `-WebDownload`. Mirrors the switch added to `wsl_setup.ps1` in 1.5.1 - lets users running the higher-level installer bypass the Microsoft Store as the distro source when the Store stalls or is policy-disabled. Existing behavior preserved when the switch is absent.
- **`Invoke-WslExe`** (`modules/utils-setup/Functions/wsl_common.ps1`): wraps `wsl.exe` via `[System.Diagnostics.Process]::Start` with `UseShellExecute = $false` and inherited std{in,out,err}. Bypasses the PowerShell pipeline entirely - wsl.exe writes directly to the terminal. Three wins: UTF-16 native output renders correctly (no PS decoder step), TTY-aware programs inside WSL detect a real terminal (nix progress bar, apt-get progress, interactive prompts), output never enters the calling function's pipeline output. `$LASTEXITCODE` is set globally to wsl.exe's exit code after `WaitForExit`. Off-Windows (Pester runners on Linux/macOS) falls back to the PS call operator so `Mock wsl.exe { ... }` can intercept; the gating uses `$IsWindows` directly to avoid env-var-based race conditions across parallel test runspaces.

### Changed

- **`wsl/wsl_setup.ps1` modularization**: full extraction of the begin / process / clean block logic into 16 named functions on the existing `modules/utils-setup` PowerShell module. Implements the design tracked in `design/wsl_setup_modularization.md`. Orchestrator drops from 670 to ~330 lines, becoming a slim sequence of named function calls instead of inline switch / foreach / nested-try-catch blocks; each function is now unit-testable in isolation. Behavior byte-identical; the pre-refactor `exit 1` paths in the orchestrator translate to phase functions that `throw` and an orchestrator `try/catch` that re-raises as `exit 1`. The pre-refactor `exit 0` after WSL service install becomes `throw` of an `ErrorRecord` with `FullyQualifiedErrorId = 'WslRestartRequired'` caught by the orchestrator.
  - **`Install-WslDistroIfMissing`** + **`Install-WslService`** + **`Invoke-WslDistroMigration`** + **`Get-WslMigrationChoice`** + **`Get-WslGhConfigFromDefault`** + **`Resolve-WslGtkThemePreference`** (`modules/utils-setup/Functions/wsl_install.ps1`): begin-block install + WSL1->WSL2 migration. Returns the resolved distro name (may differ from input when the user selects another distro during migration). `Get-WslMigrationChoice` is the only non-testable function - wraps `$Host.UI.PromptForChoice`. The migration logic *around* the choice is fully unit-testable.
  - **`Resolve-WslDistroScopes`** (`modules/utils-setup/Functions/wsl_phases.ps1`): merges `-Scope` with check-field auto-detected scopes (az/bun/conda/gcloud/k8s_*/pwsh/python/shell/terraform), runs `Resolve-ScopeDeps` with WSL2-only OmpTheme handling, strips WSL1-incompatible scopes (distrobox/docker/k8s_ext/oh_my_posh), sorts by the shared install order. Mutates `DistroRecord.scopes`.
  - **`Invoke-WslDistroCheck`** (`wsl_phases.ps1`): runs `check_distro.sh`, parses JSON, retries after interactive setup when `uid=0` but `def_uid >= 1000`, returns `$null` for root-only distros (orchestrator skips), throws on parse failure (orchestrator exits 1).
  - **`Invoke-WslBaseSetup`** (`wsl_phases.ps1`): DNS check + optional `wsl_network_fix.ps1`, SSL check + optional `wsl_certs_add.ps1`, `fix_no_file.sh`/`fix_secure_path.sh`/`upgrade_system.sh`/`install_base.sh`/`install_nix.sh`, autoexec installation, `Set-WslConf` boot block. Returns `[pscustomobject]` with effective `FixNetwork`/`AddCertificate` for orchestrator state propagation.
  - **`Sync-WslGitHubConfig`** (`wsl_phases.ps1`): writes `~/.config/gh/hosts.yml` inside the distro via a `GHEOF` heredoc when supplied lines reference `github.com`. No-op for empty / non-github input.
  - **`Sync-WslSshKeys`** (`wsl_phases.ps1`): bidirectional `id_ed25519` sync between Windows `~/.ssh` and the WSL distro. Three transfer scenarios: Windows→WSL when only Windows has the pair, WSL→Windows with optional `setup_ssh.sh` generation when neither side does, no-op when both sides do.
  - **`Install-WslScopes`** (`wsl_phases.ps1`): orchestrates docker (WSL2 system-wide systemd + traditional install), zsh (system-wide install), `nix/setup.sh` delegation with splat-built `--flag` args, distrobox (WSL2 system-wide), pwsh Windows User-scope env vars (one-shot per script run). Returns `[pscustomobject]` with `Success`/`SshKeyFp`/`PwshEnvSet` for orchestrator state threading.
  - **`Set-WslGtkTheme`** (`wsl_phases.ps1`): writes `/etc/profile.d/gtk_theme.sh` for WSL2 + WSLg distros when the requested theme doesn't match `gtkd`. WSL1 and non-WSLg are no-ops.
  - **`Set-WslGitConfig`** (`wsl_phases.ps1`): resolves missing `git user.name` / `user.email` from Windows local-user info, ADSI/LDAP, HKCU IdentityCRL, with `Read-Host` fallback; writes back to Windows global git config and runs `git config --global` inside the distro. Single-quote-safe interpolation (`O'Connor` and similar work without breaking the bash command).
  - **`Get-WslInstallVersion`** (`modules/utils-setup/Functions/wsl_provenance.ps1`): resolves `git describe --tags --dirty` / `git rev-parse --short HEAD` / full SHA on the Windows host (avoids `safe.directory` warnings).
  - **`Write-WslInstallRecord`** (`wsl_provenance.ps1`): writes the per-distro `install.json` provenance record by sourcing `.assets/lib/install_record.sh` inside the distro. Best-effort - swallows `wsl.exe` failures so a single broken distro doesn't fail the clean block.
  - **File rename**: `modules/utils-setup/Functions/wsl.ps1` → `wsl_common.ps1` to match the `do-common` / `utils-install` / `utils-setup` naming pattern. `Get-WslDistro` and `Set-WslConf` are generic WSL plumbing, not install-specific.
  - **Test infrastructure**: `tests/pester/WslSetup.Tests.ps1` now registers the `wsl.exe` `Mock` at both script scope (for orchestrator-direct calls) and inside the `utils-setup` module scope (for calls made from extracted phase functions) - the design-doc-flagged risk turned out to be solvable with a duplicate Mock declaration sharing the same body. New `tests/pester/WslSetupPhases.Tests.ps1` adds 49 unit tests across 14 of the 16 extracted functions (`Install-WslService` is exercised indirectly through `Install-WslDistroIfMissing`'s failure path; `Get-WslMigrationChoice` wraps `$Host.UI.PromptForChoice` and is interactive-only). All 9 pre-existing integration tests pass unchanged.
- Vendored PowerShell module functions refreshed from upstream `ps-modules`: `aliases-kubectl/Functions/internal.ps1`, `do-common/Functions/logs.ps1`, `do-common/Functions/net.ps1`, `do-linux/Functions/common.ps1`, `utils-install/Functions/git.ps1`. Whole-directory copy approach from 1.5.1 makes upstream sync clean.

### Fixed

- **wsl_setup.ps1 phase function output pollution -> array-vs-hashtable**: phase functions in `modules/utils-setup/Functions/wsl_phases.ps1` and `wsl_install.ps1` (`Invoke-WslDistroCheck`, `Invoke-WslBaseSetup`, `Install-WslScopes`, `Install-WslDistroIfMissing`, `Install-WslService`, `Invoke-WslDistroMigration`) called `wsl.exe` and helper scripts without capturing their output. Pre-refactor those calls were at script scope (output went to host); post-refactor they are inside functions that return values, so external-command stdout was being folded into the function's pipeline output. Symptom: after an interactive `wsl.exe --distribution $Distro` user-profile setup, `Invoke-WslDistroCheck` returned `@('<wsl output>', <hashtable>)` instead of `<hashtable>`, and the next call (`Resolve-WslDistroScopes -Check $chk`) failed with `Cannot convert "System.Object[]" value to type "System.Collections.Hashtable"`. Caught by manual Windows + WSL smoke-testing, missed by the Pester suite (mocks returned `''` which array-property access papered over). Initial fix piped every uncaptured external command through `| Out-Default` and switched `if (-not $?)` checks to `if ($LASTEXITCODE -ne 0)`; final fix replaces native `wsl.exe` calls with `Invoke-WslExe` (Process.Start with inherited stdio - see Added). Regression test: `Invoke-WslDistroCheck` now asserts the return value is a `[hashtable]` and not an array.
- **UTF-16 garble in wsl.exe native command output**: `wsl.exe --install` / `--update` / `--unregister` / `--set-default-version` write UTF-16 LE. PowerShell's pipe decoded with the wrong console encoding rendered "D o w n l o a d i n g :   U b u n t u" (every other byte = NUL = space). Fixed by routing native `wsl.exe` calls through `Invoke-WslExe`, which uses `Process.Start` with inherited stdio so wsl.exe writes directly to the terminal without PowerShell's decoding step.
- **`nix` progress bar replaced with verbose log under `wsl/wsl_setup.ps1`**: piping `wsl.exe --exec nix/setup.sh @nixArgs | Out-Default` made nix's `isatty(STDOUT_FILENO)` check return 0 (the inner program saw a pipe instead of a terminal). nix fell back to a `copying path '/nix/store/...'` line per dependency instead of the live progress bar. Same TTY-detection issue affected `apt-get` progress and any other inner program that branches on isatty. Fixed by `Invoke-WslExe` preserving the parent's stdio handles - the chain `nix → wsl.exe → terminal` is now TTY all the way (matches pre-refactor behavior).
- **macOS Pester race under `tests/hooks/pester_parallel.ps1`**: file-level parallelism via `ForEach-Object -Parallel` runs each `*.Tests.ps1` in a separate runspace within one OS process, so `$env:*` is shared. An earlier `WSL_SETUP_TESTING` env-var-based gate in `Invoke-WslExe` raced when one suite's `AfterAll` cleared the var while the other was still running, causing fall-through to `Process.Start` on a system without `wsl.exe`. Fixed by gating on `$IsWindows` directly - the production `Process.Start` path only makes sense on Windows; off-Windows always uses the PS call operator (mockable). Verified: 139/139 tests pass under the parallel runner.
- **Silent orchestrator catches**: pre-1.5.2 `wsl_setup.ps1` had three `try/catch { exit 1 }` blocks (Install-WslDistroIfMissing, Invoke-WslDistroCheck, Invoke-WslBaseSetup) with no logging - failures left the user staring at an empty exit. Each catch now logs `<phase> failed: <message>` via `Show-LogContext` before exiting. The brittle restart-required signaling (`Exception.Message -eq 'restart required'` literal string match) is replaced with a custom `ErrorRecord` whose `FullyQualifiedErrorId = 'WslRestartRequired'`; `Install-WslService` throws the ErrorRecord, the orchestrator matches on FQErrorId. Editing the user-facing message text no longer flips control flow.
- **Single-quote injection in Set-WslGitConfig**: git `user.name` / `user.email` values were interpolated into a single-quoted bash context (`git config --global user.name '$user'`). Names like `O'Connor` produced invalid bash and a theoretical injection vector. Now escapes single quotes via the standard close+escape+reopen pattern (`$user.Replace("'", "'\''")`) before interpolation.

## [1.5.1] - 2026-05-03

Polish release on top of 1.5.0. Adds a `-WebDownload` switch to `wsl/wsl_setup.ps1` for environments where the Microsoft Store distro download is slow or blocked, aligns the two repo-owned PowerShell modules with the kebab-case naming used by every other module (`SetupUtils` → `utils-setup`, `InstallUtils` → `utils-install`), simplifies `.assets/scripts/modules_update.ps1` to a whole-directory copy from the upstream `ps-modules` checkout instead of cherry-picking individual functions, and fixes a `$input` automatic-variable collision in `tests/pester/ConvertCfg.Tests.ps1` that masked test intent.

### Added

- `wsl/wsl_setup.ps1`: new `-WebDownload` switch that appends `--web-download` to every `wsl.exe --install` invocation. Bypasses the Microsoft Store as the distro source - useful when the Store download stalls (common on slow or restricted networks) or when the Store is disabled by policy. Wired into all four install code paths (no-launch install, interactive setup, admin-mode service install, post-elevation install). Existing behavior preserved when the switch is absent.

### Changed

- **PowerShell module rename**: `modules/SetupUtils` → `modules/utils-setup` and `modules/InstallUtils` → `modules/utils-install`, including the manifest filenames (`utils-setup.psd1`, `utils-install.psd1`) and module GUIDs unchanged. Aligns the two repo-owned modules with the kebab-case convention used by `do-common`, `do-az`, `do-linux`, `psm-windows`, `aliases-git`, `aliases-kubectl` (every other module under `modules/`). All 11 callers updated in one pass: `wsl/*.ps1` scripts, `.assets/lib/scopes.sh` comment, `tests/pester/{Scopes,WslSetup}.Tests.ps1`, `.assets/scripts/modules_update.ps1`, `ARCHITECTURE.md`, `design/phase_1_self_contained.md`. Anyone importing these modules directly by old name (`Import-Module SetupUtils`) needs to update the import path.
- `.assets/scripts/modules_update.ps1`: replaced the per-function cherry-pick logic with a whole-module directory copy from `../ps-modules/modules/<name>` to `./modules/<name>`. The previous design imported each function from ps-modules and rebuilt consolidated `Functions/<group>.ps1` files inline (~50 lines of nested hashtable + string-builder per module). The new approach (`Remove-Item -Recurse -Force` + `Copy-Item -Recurse`) preserves the source layout exactly, so updates from upstream don't drift on file structure. Scope reduced to the 6 externally-sourced modules (`aliases-git`, `aliases-kubectl`, `do-az`, `do-common`, `do-linux`, `psm-windows`); the two repo-owned modules (`utils-install`, `utils-setup`) are not touched by this script since they're maintained in this repo.

### Fixed

- `tests/pester/ConvertCfg.Tests.ps1`: renamed every `$input` local to `$cfgInput`. `$input` is a PowerShell automatic variable (the pipeline input enumerator); using it as a `It`-block local shadowed the automatic and caused subtle test-behavior surprises depending on whether the `It` block ran via direct invocation or pipelined. Behavior of `ConvertFrom-Cfg`/`ConvertTo-Cfg` unchanged - this is purely a test-hygiene fix.

## [1.5.0] - 2026-05-02

`nx doctor` evolves from diagnostic into actionable: every failing or warning check now prints a `Fix:` hint, full output is mirrored to `~/.config/dev-env/doctor.log`, a `nix` version floor catches the most common cryptic-flake-error class, and a new `scope_bins_in_profile` check distinguishes "binary on PATH" from "binary actually provided by nix." Setup gains crash-proof provenance via incremental `install.json` flushes plus an `exec`-instead-of-exit auto-refresh - one invocation completes in one go, and the on-disk record reflects where the script died if it ever does. The MITM probe now distinguishes cert failure from network/DNS failure before mutating `ca-custom.crt`. The `nx_surface.json` manifest extends from completers/help into dispatchers and lib-file lists - 9 generated artifacts across 5 files, with 4 parity hooks collapsed into one `check-nx-generated` hook (~600 fewer lines of regex). Managed-block markers renamed to `nix:managed` / `env:managed` to match the PowerShell `nix:*` convention, with silent auto-migration. `make release` becomes one interactive command (auto-detect version, build, prompt to tag + push). Test infrastructure: bats and Pester suites now run in parallel via the same helpers `make test-unit` uses, integration workflows exercise the full suite per run, and a new `check-no-tty-read` hook prevents the silent-hang pattern from re-entering the codebase.

### Added

- `nx doctor`: each failing or warning check now prints a `Fix: <command-or-pointer>` hint indented under the check line, so the common remediation (`nx self sync`, `nx profile regenerate`, `nx upgrade`, re-run `nix/setup.sh`, etc.) is visible without re-deriving it from the failure message. All 13 checks have a remediation populated; absence is allowed (the new 3rd tab field on the `_check_<name>` return contract is optional and back-compat). Combined-failure cases (e.g. `cert_bundle` when both the bundle and VS Code env are missing) join remediation strings with ` && ` so the rendered Fix is valid shell, not broken syntax. Remediations referencing the install path lead with the durable URL (`https://nixos.org/download`) since `nx doctor` is meant to work from `~/.config/nix-env/` after the source repo is gone.
- `nx doctor`: writes a plain-text diagnostic log to `~/.config/dev-env/doctor.log` on every non-`--json` run (overwritten per run, atomic via temp + rename). Header carries date, host, invoking shell, and resolved `ENV_DIR`/`DEV_ENV_DIR`; body mirrors the terminal output without ANSI codes. The path is printed at the end of the summary only when failures or warnings exist - clean runs stay silent. Designed to be a shareable artifact when asking for help.
- `nx doctor --json`: each check entry in `.checks[]` now includes a `remediation` field (empty string for `pass`, populated for `warn`/`fail` when the check supplies one). Existing consumers reading `name`/`status`/`detail` are unaffected.
- `nx doctor`: `nix_available` check now also enforces a nix version floor of 2.18 (the flake-stability era used by current nixpkgs-unstable). Older nix produces cryptic flake errors; the check now FAILs with a clear remediation pointing at the official Nix install URL. Parses the trailing X.Y[.Z] from `nix --version`, which correctly handles both vanilla `nix (Nix) 2.18.1` and Determinate's `nix (Determinate Nix 3.6.5) 2.34.1` format.
- `nx doctor`: new `scope_bins_in_profile` behavior check - for each scope's `# bins:`, asserts the binary lives under `~/.nix-profile/bin/` specifically, not just somewhere on `$PATH`. Catches the case where a binary is present from a system install or another tool but nix never actually provided it (silently broken scope; `nx upgrade`/uninstall would leave the user with a binary they can't manage). Skipped when `~/.nix-profile/bin` is absent. Complements the looser `scope_binaries` check, which stays as a `WARN` for "PATH-resolvable" while the new check is a `FAIL` for "actually nix-managed." Scopes whose `# bins:` value starts with `(` (e.g. `(external-installer)`) are treated as opt-out sentinels: `conda.nix` uses this since miniforge installs to `~/miniforge3/bin/`, not the nix profile.
- `install_record.sh`: new `_ir_flush <status> [error]` helper for incremental writes. `nix/setup.sh` now calls it at every `_ir_phase` boundary so `~/.config/dev-env/install.json` reflects the *currently-running* phase even when the script is killed via SIGKILL/OOM and the EXIT trap never fires. The previous design only wrote at EXIT, losing provenance for exactly the failure modes where it's most useful. `installed_at` is captured once per run and reused across all flushes (cached in `_IR_INSTALLED_AT`), so it represents "when did this install start" rather than "when was the record last touched."
- `install_record.sh`: new `bash_version` field (`BASH_VERSINFO[0].BASH_VERSINFO[1]`) in both jq and fallback paths, surfaced by `nx version` as a `Bash:` line. Distinguishes Apple's frozen 3.2 from modern bash 5+ at a glance; useful for triaging "is this a bash 3.2 path failure?" without asking.
- `nix/setup.sh`: `phase_bootstrap_refresh_repo` now `exec`s the new `setup.sh` after a successful repo refresh instead of exiting and asking the user to re-run. The user invocation completes in one go - no more "did anything happen?" surprise. `NX_REEXECED=1` is exported as a loop guard so the post-exec invocation skips the refresh phase entirely. `exec` failures fall through to `set -e`, so the EXIT trap still records the failure.
- `phase_nix_profile_mitm_probe`: distinguish cert failure from network/DNS failure before triggering `cert_intercept`. The probe now runs a second `curl -k` (insecure) probe on first failure: if the bypass probe succeeds, the original failure was cert-related and `cert_intercept` is the right remedy; if the bypass probe also fails, the network is the problem and skipping interception prevents `ca-custom.crt` from being polluted with unrelated bytes. New `_io_curl_probe_insecure` wrapper in `nix/lib/io.sh` lets bats tests stub the bypass probe.
- `_io_step "<label>"` helper added to `.assets/lib/helpers.sh` for structured configure-script failure reporting. Configure scripts call `_io_step` before each non-trivial action; on failure, `_io_run` (in `nix/lib/io.sh`) extracts the LAST step marker from captured stderr and prepends `failed at step: <label>` to the error output. Users hitting a configure failure now see *which* part of the script died, not just the raw error stream. Markers are silent on success (existing `_io_run` behavior already discards captured stderr on success). `nix/configure/conda.sh` is instrumented as the demonstration; other configure scripts can adopt incrementally.
- Parallel test execution: `make test-unit` (and the `bats-tests` / `pester-tests` pre-commit hooks) now run files in parallel - bats via `xargs -P 4`, Pester via `ForEach-Object -Parallel` inside a single `pwsh` session (avoids paying ~3s startup per file). Helpers: `tests/hooks/run_bats.py` for the changed-file bats hook, `tests/hooks/run_pester.py` for the changed-file Pester hook, and `tests/hooks/pester_parallel.ps1` for full-suite parallel runs (used by `make test-unit` and the integration workflows). Both Pester helpers wrap each runspace in try/catch with a separate `$errBag` so a worker that crashes before `Invoke-Pester` returns a result is surfaced as a failure instead of silently passing. Local timeouts use `timeout`/`gtimeout` with auto-detection so the helpers work on stock macOS without coreutils.
- `tests/bats/diagnose.sh`: hang-diagnosis helper that runs each bats file with a per-file 30s budget and tags the output `PASS|FAIL(N)|HANG` so you can identify which file wedges a `make lint-all HOOK=bats-tests` run. Strips env vars known to cause hangs (proxy, GH_TOKEN, NIX_ENV_TLS_PROBE_URL) before running.
- `check-no-tty-read` pre-commit hook (`tests/hooks/check_no_tty_read.py`): forbids `read ... </dev/tty` in `.assets/`, `nix/`, `wsl/`, `modules/` without a `# tty-ok` self-attestation marker on the same line. The `read </dev/tty` pattern silently hangs in interactive shells (it bypasses stdin redirects and reads from the *session's* controlling tty), passes silently in CI/headless contexts (no controlling tty -> `open` fails -> fallback fires), so authors mistake it as safe. Hook prevents the trap from re-entering the codebase. Reference call sites with the `[ -t 0 ]` guard pattern: `nix/configure/conda_remove.sh` and `.assets/lib/nx_lifecycle.sh:_nx_self_dispatch`.
- `tests/bats/test_nx_doctor.bats`: ~250 lines of new coverage for Fix hint rendering (pass / warn / fail paths), the `doctor.log` write (header, ANSI stripping, path-printed-only-on-fail/warn, JSON skip), JSON `remediation` field, version-floor parsing edge cases (Determinate's wrapper format, missing version, below floor), `cert_bundle` combined-failure remediation, and the `(external-installer)` sentinel skip. `tests/bats/test_install_record.bats`: 7 new tests covering `bash_version` (jq + fallback), `_ir_flush` defaults / explicit status / `_ir_skip` no-op, and `installed_at` stability across multiple flushes + final write.

### Changed

- **Manifest-driven generation extended to dispatchers and lib-file lists** (Block D, item #1). `tests/hooks/gen_nx_completions.py` now emits 4 additional artifacts from `nx_surface.json`: `nx_main`'s `case "$cmd" in` body in `.assets/lib/nx.sh`, the `switch ($subCmd)` arms in PowerShell's `nx profile` dispatcher in `_aliases_nix.ps1`, and the `for X in <files>; do` lib-file lists in 3 sync/audit sites (`bootstrap.sh:phase_bootstrap_sync_env_dir`, `nx_lifecycle.sh:_nx_self_sync`, `nx_doctor.sh:_check_env_dir_files`). Total: 9 generated regions across 5 files, all derived from one manifest. Adding a verb is now manifest + regenerate; adding a family file is `family` field + regenerate. The four `check-nx-{completions,profile-parity,dispatch-parity,lib-files-parity}` hooks are collapsed into one `check-nx-generated` hook that diffs every region against the generator's expected output - generation is strictly more powerful than parsing-and-diffing, so the same correctness guarantee with one mental model and ~600 fewer lines of regex.
- `nx_surface.json`: every verb now declares its `family` (`pkg`, `scope`, `profile`, `lifecycle`). Used by the generator to derive bash handler names (`_nx_<family>_<verb>` for non-subverb verbs) and to compute the family-file list emitted to all 3 sync/audit sites. Old hand-authored handler names that didn't match the convention have been renamed for consistency: `_nx_lifecycle_self` → `_nx_self_dispatch` (matches `_nx_scope_dispatch`, `_nx_profile_dispatch`, etc. - all subverb-routing verbs use the `_dispatch` suffix).
- `_aliases_nix.ps1`: extracted the inline `'uninstall' { ... }` switch arm body (~30 lines of profile cleanup logic) into a `_NxProfileUninstall` function placed alongside the other `_NxProfile*` helpers. The `nx profile` dispatcher is now pure routing - precondition for generating the switch arms from the manifest. Behavior unchanged.
- `nx_main` case arms now drop dead `"$@"` forwarding for verbs that take no args/flags/subverbs (`upgrade`, `rollback`, `prune`, `gc`, `version`, `help`, `list`). Functions never read `$@` so this was always a no-op; the generator omits it to make the dispatcher match function intent.
- **Managed-block marker rename** (Block D, item #11). The two bash/zsh managed blocks have been renamed to match the `nix:*` convention already used by the PowerShell regions: `# >>> nix-env managed >>>` → `# >>> nix:managed >>>` (nix-specific block) and `# >>> managed env >>>` → `# >>> env:managed >>>` (generic env block). The previous names differed only in word order and were a routine source of typos / confusion. **Existing users are auto-migrated** silently on their next `nx profile regenerate` (or `nx upgrade` / `nx setup`, which call regenerate internally): `_nx_profile_regenerate` strips legacy-named blocks before writing new-named ones, so users transitioning from <= 1.4.x never end up with duplicates. `nx doctor`'s `shell_profile` check accepts both names as a valid managed block (no false-positive failures during the transition window). `nix/uninstall.sh` removes both names. The legacy-marker handling lives in code marked `# MIGRATION:` and is safe to drop in a subsequent major release after the install base has had time to migrate (cleanup plan: `design/marker_rename_cleanup.md`). PowerShell regions were already `nix:*` prefixed - no PS-side changes.
- `make release`: end-to-end release flow with one interactive confirmation. Auto-detects the version from the latest `## [X.Y.Z] - YYYY-MM-DD` heading in `CHANGELOG.md` (override with `make release VERSION=X.Y.Z` for hotfix builds). Enforces four preconditions: branch must be `main` (no accidentally tagging from a feature branch), worktree must be clean, local `HEAD` must match `origin/main` after a `git fetch` (so the tag always points at a published commit), and `vX.Y.Z` must not already exist locally *or* on origin (catches the "forgot to add a new release section" mistake before the tarball is built). After the tarball builds, prompts `Tag vX.Y.Z at HEAD and push to origin? [y/N]`: `y` runs `git tag -a` + `git push origin vX.Y.Z` (triggers `release.yml`); anything else prints the manual commands as an escape hatch (lets you inspect the tarball first). One target replaces the previous "build + print + manually tag + manually push" four-step dance.
- `docs/decisions.md`: added `### Why nix gc runs in post-install by default` section capturing the WSL VHD ratchet + maintainer-trust assumption that motivates GC-on-every-setup. Closes a documentation gap that left an intentional architectural choice looking like a reliability oversight to external reviewers. Cross-linked from ARCHITECTURE.md §3a post-install dispatch table.
- `docs/decisions.md`: clarified the Nix vs Homebrew comparison row for "Reproducible pins" - distinguishes per-user `flake.lock` (per-machine reproducibility) from `nx pin set <rev>` (cross-machine/team reproducibility). The previous wording conflated the two.
- Integration workflows (`test_linux.yml`, `test_macos.yml`): label-trigger and matrix defaults expanded to `--shell --pwsh --k8s-base --conda` + prompt engine so conda's external installer + the Pester runtime are exercised on every PR. Bats coverage expanded from one file to the full suite (parallel via `xargs -P 4`); Pester runs the full suite via the same helper `make test-unit` uses (with `Install-Module Pester` step on Linux runners that don't preinstall it). Uninstaller verification adds conda cleanup checks (`~/miniforge3` + `# >>> conda initialize >>>` block both removed). macOS workflow pins every step shell to `/bin/bash` so the bash 3.2 compatibility constraint is genuinely tested, not bypassed by brewed bash 5 on PATH.

### Fixed

- `Invoke-GhRepoClone` (`modules/utils-install/Functions/git.ps1`): guard the SSH probe with `Get-Command ssh -ErrorAction SilentlyContinue`. On Windows PowerShell hosts where OpenSSH is not on PATH (relevant when `wsl/wsl_setup.ps1` runs on a stock Windows host), the bare `ssh -T git@github.com` call previously threw under `$ErrorActionPreference = 'Stop'` and aborted the clone before HTTPS fallback could engage. Now resolves cleanly to HTTPS when `ssh` is unavailable.
- `git_resolve_branch` (`.assets/config/shell_cfg/aliases_git.sh`): rewrite `(|el|elop|elopment)` regex to `(el|elop|elopment)?`. BSD grep on macOS silently fails to match the empty-alternative form, so `git_resolve_branch ""` / `git_resolve_branch "d"` returned the literal regex pattern instead of resolving to `dev`/`development`. Same pattern lurked in the `gbda` alias - fixed too. Caught by the integration workflow's full bats suite on macos-15.
- macOS portability: `Makefile` `test-unit` target uses a shell glob instead of `find -maxdepth` (GNU extension); `tests/hooks/run_bats.py`, `tests/bats/diagnose.sh`, and `nx_doctor.sh`'s `_check_version_skew` now detect `timeout` vs `gtimeout` instead of hard-requiring GNU coreutils. All four were silently broken on stock macOS - the timeout fallback meant no-coreutils macOS users got `command not found` (`Makefile`, `diagnose.sh`) or silently skipped checks (`run_bats.py`, `nx_doctor.sh`).
- `_aliases_nix.ps1`: dropped two unused locals (`$baseProfileDst`, `$nixBinUvx`) in `_NxProfileRegenerate`. PSScriptAnalyzer flagged them as `PSUseDeclaredVarsMoreThanAssignments` - they were vestigial from earlier iterations where the path was used in code that has since been inlined into the region literal. Behavior unchanged.

## [1.4.0] - 2026-05-01

This release introduces the **manifest-driven nx CLI surface** - `.assets/lib/nx_surface.json` is the single source of truth for verbs, subverbs, aliases, flags, completer references, and `nx help` text. Adding a verb or flag is a one-file edit, regenerated into bash/zsh/PowerShell completers and the `nx help` body via one Python script. Four pre-commit parity hooks defend the surface against drift in any direction (completer files, PS `nx profile` dispatcher, bash `nx_main` dispatcher, lib-file installer/audit lists). Other highlights: `nix/setup.sh` auto-refreshes the source repo at start (with `--skip-repo-update` opt-out), `nx doctor` adds three new checks closing silent-failure gaps, the monolithic `nx.sh` is split into four verb-family files, and `nx_doctor.sh` is refactored into a registry pattern.

### Added

- `nix/setup.sh`: auto-refresh the source repo from upstream at start (`phase_bootstrap_refresh_repo` in `nix/lib/phases/bootstrap.sh`), mirroring `wsl/wsl_setup.ps1`'s `Update-GitRepository`. Uses the same cheap `ls-remote` pre-check (no fetch when remote tip already matches the local tracking ref). On a successful update, the script exits 0 with `repository updated to <upstream> - run the script again`. Skips silently when the working tree has uncommitted changes or HEAD has diverged from upstream (protects feature-branch dev work), when not in a git work tree (tarball install), when `git` is unavailable, or when no upstream tracking branch is configured (e.g. detached HEAD on CI).
- `nix/setup.sh --skip-repo-update`: opt-out flag for the auto-refresh, intended for repo-developer iteration ("test my uncommitted changes to setup.sh") and for callers that already refreshed the repo themselves. Wired into bash/zsh/PowerShell completers for `nx setup`. `wsl/wsl_setup.ps1` now passes it to `nix/setup.sh` since it already runs `Update-GitRepository` at script start.
- `.assets/lib/nx_surface.json`: declarative manifest for the `nx` CLI surface (verbs, subverbs, aliases, flags, dynamic completer references, summaries). Single source of truth for the completion generator, `nx help` generator, and the four parity hooks below.
- `tests/hooks/gen_nx_completions.py`: generator that emits bash/zsh/PowerShell tab completers AND the `_nx_lifecycle_help` body from `nx_surface.json`. Adding a verb or flag is a one-file edit (the manifest) instead of a four-file edit (parser + 3 completers). Side effects vs. the previous hand-written completers: zsh now offers `nx doctor` flags (`--strict`, `--json`) and `nx overlay` subverbs (`list`, `status`) which were previously missing; bash and zsh both now complete subverb aliases (e.g. `rm` for `scope remove`); bash groups subverbs sharing a completer into one elif (4 lines instead of 12 for `scope show|edit|remove|rm`).
- `nx help` text is now generated from `nx_surface.json`. The `_nx_lifecycle_help` body is wrapped with `# >>> nx-help generated >>>` / `# <<< nx-help generated <<<` markers and replaced in-place by the generator. Verb summaries, args representations (`<query>`, `<packages...>`, `[flags...]`), and the `(nx <verb> help)` hint for verbs with subverbs all derive from the manifest. Eliminates the verb-summary duplication (previously both heredoc and manifest had their own copies). Adds optional `help_args` schema field (used by `setup` to render `[flags...]` since its primary surface is passthrough flags, not positional args).
- `nx install` accepts `add` as an alias and `nx list` accepts `ls` - both were silently honored by the bash dispatcher but never declared in `nx_surface.json`, so completers and `nx help` never suggested them. Now in the manifest, surfaced everywhere.
- `check-nx-completions` pre-commit hook (`tests/hooks/check_nx_completions.py`): asserts the committed completer files **and** the `_nx_lifecycle_help` body match what the generator would emit from `nx_surface.json`. Catches drift in either direction - hand-editing a completer/help block, or editing the manifest without regenerating. Triggers on changes to the manifest, any generated artifact, or the generator/checker scripts.
- `check-nx-profile-parity` pre-commit hook (`tests/hooks/check_nx_profile_parity.py`): asserts the bash and PowerShell `nx profile` dispatchers expose the same subverbs. The two dispatchers are intentionally independent (they manage structurally different files - bash/zsh rc with `# >>> nix-env managed >>>` blocks vs PowerShell `$PROFILE` with `#region nix:* ... #endregion` regions) but their user-facing surface must stay in sync. Caught real drift on first run: PS dispatcher had no explicit `'help'` case (fell through to `default`); fixed by extracting the help text into `_NxProfileHelp` and dispatching both `'help'` and `default` to it, matching bash's `help | *)` pattern.
- `check-nx-dispatch-parity` pre-commit hook (`tests/hooks/check_nx_dispatch_parity.py`): asserts every verb (and alias) in `nx_main`'s `case "$cmd" in` block matches `nx_surface.json` and vice versa. Caught the `add`/`ls` alias drift on first run.
- `check-nx-lib-files-parity` pre-commit hook (`tests/hooks/check_nx_lib_files_parity.py`): asserts the 7 nx lib files (`nx.sh`, `nx_pkg.sh`, `nx_scope.sh`, `nx_profile.sh`, `nx_lifecycle.sh`, `nx_doctor.sh`, `profile_block.sh`) appear in all three places that install or audit `~/.config/nix-env/`: `phase_bootstrap_sync_env_dir` (bootstrap.sh), `_nx_self_sync` (nx_lifecycle.sh), and `_check_env_dir_files` (nx_doctor.sh). Adding a family file previously required touching 3 places with nothing to enforce sync; this hook closes the drift loop. Doctor's check legitimately includes `flake.nix` and `config.nix` as auxiliaries - the hook subtracts those before comparing.
- `nx doctor`: three new checks closing gaps where broken installs were silently fine until something else hit them. `env_dir_files` verifies that `~/.config/nix-env/{flake.nix,nx.sh,nx_doctor.sh,profile_block.sh,config.nix}` are all present (a sync that failed mid-run or a manually deleted file would otherwise surface as opaque `nx` / `nix profile upgrade` errors). `shell_config_files` parses the managed block in the invoking shell's rc and verifies every `~/.config/shell/<file>` it references exists on disk (catches the case where `aliases_nix.sh` is missing - that one's sourced unguarded and spams the terminal on every shell start). `nix_profile_link` verifies `~/.nix-profile` is a live symlink (a dangling target breaks every nix-built binary even though `nix profile list` still shows `nix-env`).
- `tests/bats/test_nx_zsh.bats`: 12 runtime-zsh smoke tests covering the documented zsh trip-points (sourcing, family-file load, `compdef`/`compinit` guard in `completions.zsh`, glob-nomatch on empty overlay dir, `_nx_find_lib` BASH_SOURCE fallback) and one entry-point per family dispatcher (pkg/scope/profile/lifecycle). Bats itself runs under bash; each test invokes `zsh -c "source nx.sh && nx_main ..."` so any zsh parse/expansion issue breaks the test. Skipped when zsh isn't installed (keeps non-zsh dev machines happy; CI always runs them since zsh is on `ubuntu-slim` and `macos-15` by default). Complements the static `check-zsh-compat` hook - the static check catches known patterns at edit time, the runtime tests catch whatever zsh actually chokes on.
- `NX_LIB_DIR` env var: explicit override for `_nx_find_lib`'s lookup path, takes precedence over BASH_SOURCE-based auto-discovery and the zsh `$HOME/.config/nix-env` fallback. Lets `tests/bats/test_nx_zsh.bats` point at the source repo's `.assets/lib/` instead of copying 7 files into the test's mock ENV_DIR per test. The fallback test still exercises the zsh `BASH_SOURCE`-empty path because `marker.sh` isn't in `NX_LIB_DIR`.

### Changed

- `nx.sh`: split from a single 1300-line file into a 200-line entry point plus four verb-family files (`nx_pkg.sh`, `nx_scope.sh`, `nx_profile.sh`, `nx_lifecycle.sh`) sourced at startup. `nx.sh` keeps the shared helpers (`_nx_read_pkgs`, `_nx_apply`, `_nx_scopes`, `_nx_find_lib`, etc.) and a flat dispatcher that routes each verb to `_nx_<family>_<verb>`. Behavior-preserving: all 156 nx bats tests pass unchanged. The four family files use the same `install_atomic` sync as `nx.sh` (concurrent shells may source them mid-write); `_nx_self_sync` and `phase_bootstrap_sync_env_dir` were updated to copy them too. `check-zsh-compat` hook scope extended to cover the new files. Doctor's `env_dir_files` check now also verifies the four family files are present (their absence breaks `nx`).
- `nx_doctor.sh`: refactored from 13 inline `if/then/_check` blocks into a registry pattern. Each check is now a self-contained `_check_<name>` function returning `pass|warn|fail<TAB><detail>` (or empty for skip); a single `_run_check` runner iterates the `CHECKS` list and parses the result. Adding a check is now a 10-line function plus a one-line registration. JSON schema and check ordering are byte-identical to before; all 24 bats tests pass unchanged.
- `check-zsh-compat` hook: smarter BASH_SOURCE detection - no longer requires `# zsh-ok` markers for the four legitimate patterns: default-value form `${BASH_SOURCE[N]:-...}`, `||` fallback on the same line, equality test `[ "${BASH_SOURCE[0]}" = "..." ]`, and code inside an `if [ -n "${BASH_SOURCE[0]:-}" ]` guard block. Also masks single-quoted string literals before applying rules so emitted text like `printf 'complete -W "..."'` doesn't trip the bash-completion-API rules. The numeric-subscript rule now exempts BASH_SOURCE accesses that pass the same safety checks. Removed all 5 `# zsh-ok` markers (3 in `nx.sh`, 1 in `nx_profile.sh`, 1 in `aliases_nix.sh`) - they're now redundant. Inline suppression remains as an escape hatch for genuinely-unusual cases. Verified with regression tests: hook still flags 9/9 deliberate violations, skips 6/6 safe-form patterns.
- `Update-GitRepository` (`modules/utils-install/Functions/git.ps1`): added a `git ls-remote --heads` pre-check that skips the always-on `git fetch --tags --prune --prune-tags --force` when the remote tip already matches the local tracking ref. Cuts several seconds off `wsl/wsl_setup.ps1`'s startup repo-freshness check on lower-end systems with slow disks (fetch always rewrites `FETCH_HEAD`/packed-refs even on a no-op). Upstream resolution is now a single `rev-parse --abbrev-ref --symbolic-full-name @{upstream}` call (replaces the `git remote` + `git branch --show-current` pair) and the post-fetch HEAD/upstream comparison is collapsed into one `rev-parse HEAD upstream`. The 0/1/2 return contract, retry loop, and `--prune-tags --force` semantics on the fetch path are unchanged.

### Fixed

- `nx doctor` `shell_profile` check: now audits only the rc file of the **invoking shell** instead of always checking both `~/.bashrc` and `~/.zshrc`. `nx.sh` (sourced into the user's interactive shell) detects bash vs zsh from `$BASH_VERSION`/`$ZSH_VERSION` and passes it to `nx_doctor.sh` via `NX_INVOKING_SHELL`. Removes the false positive where a legacy `.zshrc` (e.g. left over from a previously-installed zsh) failed `nx doctor` from a bash session. Pwsh continues to own its own check via `nx profile doctor` (in `_aliases_nix.ps1`) - same self-only contract, consistent across all three shells.
- `nx_doctor.sh` `_invoking_rc()` fallback chain: when `NX_INVOKING_SHELL` isn't set (direct invocation: `bash .assets/lib/nx_doctor.sh`, bats tests without the env var, etc.), the function now falls back to in-script `$ZSH_VERSION` (handles `zsh nx_doctor.sh`) then to `basename $SHELL` (the user's login shell - covers `bash nx_doctor.sh` from a zsh terminal where the script-side $BASH_VERSION would otherwise pick the wrong rc). Final fallback remains bash. New bats test pins the `$SHELL` fallback. The wrapper-set `NX_INVOKING_SHELL` is unchanged - this only affects direct invocations.

## [1.3.1] - 2026-04-30

### Added

- `check-zsh-compat` hook: new rule flagging for-loops over unquoted globs (the pattern that bit `nx scope tree` on macOS), and broader file scope - now also lints `.assets/lib/nx.sh` and `.assets/lib/profile_block.sh`, both sourced into the user's interactive shell via the `nx()` wrapper. The hook is now scope-agnostic; file selection lives entirely in `.pre-commit-config.yaml`.
- `install_atomic` helper in `.assets/lib/helpers.sh`: copy a file via temp-file + same-filesystem rename so concurrent readers never see a partial file. Sourced from `nix/setup.sh` (used by `phase_bootstrap_sync_env_dir`) and from `nix/configure/profiles.{sh,zsh}` (used by `_install_cfg_file`).

### Changed

- `.assets/lib/nx.sh` and `.assets/lib/profile_block.sh`: convert all bare `name() {` function definitions to `function name() {` to match zsh-safe style enforced for shell-sourced scripts. The few legitimate bash-isms (`BASH_SOURCE`-with-fallback in `_nx_find_lib`, the file-end exec guard, and the `complete -W` literal that's emitted text rather than a runtime call) are marked with inline `# zsh-ok` suppressions.
- CI workflows: consolidated the `test:linux` and `test:macos` PR labels into a single `test:integration` label that triggers both Linux and macOS integration runs (`test_linux.yml`, `test_macos.yml`, plus the docs that referenced the old labels).

### Fixed

- `completions.zsh`: guard `compdef` with `autoload -Uz compinit; compinit -i` when the completion system has not been initialized yet. macOS' default zsh setup does not run `compinit`, which caused `command not found: compdef` on first source. The guard is a no-op when `compinit` has already run elsewhere (e.g. via Oh My Zsh).
- `nx.sh`, `functions.sh`: replace bash-idiomatic `for f in "$dir"/*.ext` loops with `find` piped into `while read`. zsh's default `nomatch` option aborts the command on unmatched globs (`nx_main:217: no matches found: .../local_*.nix`) instead of leaving the literal pattern for the `[ -f "$f" ]` guard to filter; `find` sidesteps both shells' glob behavior with no shell-option side effects on the user's interactive shell. Affects `nx scope list`, `nx scope tree`, `nx overlay`, the pwsh cache cleanup in `_nx_clear_pwsh_cache`, and the cert-bundle helper in `functions.sh` whenever the target dir contains no matching files (typical on a fresh macOS setup with no overlay scopes).
- Race condition during `nix/setup.sh` rerun where the first invocation after a finished setup printed `~/.config/nix-env/nx.sh: line N: Garbage: command not found` (or similar text from inside the `cat <<'EOF' ... EOF` help heredoc), `EOF: command not found`, then a syntax error near `;;`. Cause: `cp` used in `phase_bootstrap_sync_env_dir` and `_install_cfg_file` truncates the destination and writes in chunks; if the user's shell sources the file mid-write (e.g. via the `nx()` wrapper in another terminal, bash completion, or the post-setup "Restart your terminal" call-out itself), it reads a half-written file - heredoc body without its opening `<<'EOF'` line, so the body lines get parsed as shell commands. Replaced with `install_atomic` (temp-file + same-filesystem rename, atomic on POSIX). Empirically verified: 5 partial-read failures in 200 concurrent `cp` writes vs. 0 failures with `install_atomic`.
- `docs/releasing.md`: tarball download example now points at GitHub's `releases/latest/download/envy-nx.tar.gz` redirect instead of a hard-coded `v1.2.0` URL that drifted with every release.

## [1.3.0] - 2026-04-30

### Added

- `scop/pre-commit-shfmt` hook for formatting bash scripts with `shfmt`.
- `docs/nx.md`: comprehensive user guide for the `nx` CLI - command surface table, tab-completion coverage (bash/zsh/PowerShell), per-functionality chapters (package management, scopes, lifecycle, maintenance). Wired into `mkdocs.yml` nav.

### Changed

- extended `k8s_dev` scope with crane and kyverno cli.
- moved `.assets/provision/gh_helpers.sh` to `.assets/lib/helpers.sh` so it can be sourced from the nix path (used by `nix/configure/conda.sh` for `download_file`); added `helpers` to the `check-bash32` hook regex.
- `nix/configure/az.sh`: pass `--fix_certify true` on macOS too (was Linux-only) - keychain-intercepted certs now land in `~/.config/certs/ca-custom.crt`, so the same patch path applies cross-platform; safe no-op when no custom bundle exists.
- `nx setup`: removed the interactive clone-path prompt. Primary path is `install.json:repo_path` when it points to a valid envy-nx checkout (respects forks / non-canonical clones); falls back to canonical `~/source/repos/szymonos/envy-nx` when the recorded path is unset or stale, cloning on demand. Stale-fallback case prints a one-line notice.

### Fixed

- `validate_docs_words` hook: tokenize raw content first for cspell.
- added `python3` to the `python` scope to offer a common Python interpreter for VSCode and other tools.
- formatted all bash scripts with `shfmt` pre-commit hook.
- `nix/configure/conda.sh`: wrap `fixcertpy` in `conda activate base` / `conda deactivate` so the cert patch lands on conda's own certifi (was previously running against whichever pip was on PATH and silently no-op for conda).
- pwsh `nix:path` region: append both `~/.local/share/powershell/Scripts` and `~/.local/share/powershell/Modules` to `$env:PATH`. Scripts is needed so `Install-PSResource -Type Script` outputs are invocable as commands. Modules is needed to silence PSResourceGet's `ScriptPATHWarning` - a noisy WARNING that fires on every install on Linux because the check (incorrectly) probes the Modules dir, not Scripts. System pwsh provides both via `/etc/profile.d/`, nix-installed pwsh does not. Verified end-to-end with `Install-PSResource pester -Reinstall`.
- `nx gc` and `nx upgrade`: clear stale pwsh module-analysis cache (`~/.cache/powershell/ModuleAnalysisCache-*`, `StartupProfileData-*`) - both reference module paths that go stale after a nix store GC or pwsh upgrade, causing `Install-PSResource` to fail with `Could not find a part of the path .../Modules/PSReadLine/<version>/PSReadLine.format.ps1xml`. Cache regenerates on next pwsh launch.
- `nix/setup.sh --remove conda`: now also cleans up the on-disk miniforge install via the new `nix/configure/conda_remove.sh` hook (lists user envs first, prompts for confirmation, runs `conda init --reverse` to clean shell rc, then deletes `~/miniforge3`). Skips the prompt under `--unattended`. Previously `--remove conda` only updated `config.nix` and left the install on disk - asymmetric with the install path.

## [1.2.0] - 2026-04-28

### Added

- `check-zsh-compat` pre-commit hook validating bash_cfg scripts for zsh compatibility
- `nx setup [flags...]` command to run `nix/setup.sh` from anywhere, with auto-clone when repo is missing; shows repo path and branch in a prominent banner
- `nx self update [--force]` command to update the source repository (git pull or force-reset)
- `nx self path` command to print the recorded source repository path
- Install record (`install.json`) now includes `repo_path` and `repo_url` fields for repository tracking
- `nx version` now displays the source repository path
- Tab completions for `setup` (with all setup.sh flags) and `self` subcommands (bash + zsh)
- Zsh tab completions for `nx` command (`completions.zsh` using `compdef` API)
- PowerShell tab completions for `setup` and `self` subcommands
- Bats tests for `_nx_read_install_field`, `_nx_self_sync`, `nx self`, `nx setup`, and `install_record` repo fields
- Bats tests for `_io_pwsh_nop`/`_pwsh_nop` wrapper path resolution, `LD_LIBRARY_PATH` clearing, and `share/powershell` PATH cleanup
- Pester tests for PowerShell `nx` argument completer
- VS Code Server PATH setup: `setup_vscode_server_env` writes nix PATH entries to `~/.vscode-server/server-env-setup` so extensions (e.g. PowerShell) find nix-installed tools without a login shell

### Changed

- Renamed `.assets/config/bash_cfg/` to `.assets/config/shell_cfg/` with extension convention (`.sh` shared, `.bash` bash-only, `.zsh` zsh-only)
- Durable shell config path changed from `~/.config/bash/` to `~/.config/shell/`
- Bash completions for `nx` extracted from `aliases_nix.sh` into standalone `completions.bash`
- `check-zsh-compat` hook: add guard-aware rules for numeric array subscripts, `BASH_SOURCE`, bash completion API; support `# zsh-ok` inline suppression
- `check_changelog` hook: enforce `### Added` / `### Changed` / `### Fixed` section order within each release
- Extracted VS Code Server helpers (`setup_vscode_certs`, `setup_vscode_server_env`) from `certs.sh` into new `vscode.sh`
- PowerShell profile regions now use `$HOME`-relative paths instead of absolute resolved paths
- Removed redundant `local-path` profile region (already handled by `profile_base.ps1` sourced via `nix:base`)
- Makefile: `lint`/`lint-diff`/`lint-all` accept `HOOK=id` to run a single hook; moved `prek install` to dedicated `hooks-install` target; added `hooks` (list IDs) and `hooks-remove` targets

### Fixed

- Zsh compatibility: replace numeric array indexing in `sysinfo` function with `read` to avoid 0-based/1-based mismatch
- `LD_LIBRARY_PATH` glibc conflicts when running `nix/setup.sh` from pwsh: unset at script entry, clear inside all `pwsh -nop` invocations via `_pwsh_nop`/`_io_pwsh_nop` wrappers (pwsh .NET runtime re-injects it at startup), and clear in interactive PowerShell profile
- `_pwsh_nop`/`_io_pwsh_nop` wrappers: use full `~/.nix-profile/bin/pwsh` path instead of bare `pwsh` to avoid resolving to the unwrapped `share/powershell/pwsh` binary (no `LD_LIBRARY_PATH` setup, crashes with missing libicu); strip `share/powershell` from PATH at `nix/setup.sh` entry
- `nix:uv` profile region: use full nix path for `uvx` completion to avoid command-not-found during profile load
- WSL git config: source nix profile in StringBuilder so `git` is in PATH on bare distros (e.g. Debian)
- `setup_gh_repos.sh`: source nix profile fallback chain for nix-installed `git`; fix unbound `cloned` variable under `set -u`
- Zsh compatibility: use `function` keyword in bash_cfg function definitions to prevent alias expansion conflicts

## [1.1.0] - 2026-04-26

### Added

- `vim_setup.sh` script for configuring vim and setting it up as the default editor for git and gh on Linux (global or user-scoped)
- Structured logging system: `setup_log.sh` creates/rotates log file, `io.sh` provides `info`/`ok`/`warn`/`err` helpers that write colored output to terminal and plain-text markers to log file
- `_io_run` try/catch wrapper: captures stderr to temp file, shows on terminal and logs on failure, discards on success - preserves nix progress bar and tty detection
- `Get-GhReleaseLatest` in `wsl_setup.ps1` to resolve GitHub release versions from Windows host without `gh` CLI
- `module_manage.ps1` script for managing vendored PowerShell modules (clone/update from upstream repos)
- Vendored PowerShell modules: `do-common`, `do-linux`, `do-az`, `psm-windows`, `aliases-git`, `aliases-kubectl`

### Changed

- Moved pwsh from system-prefer tier to always-nix; deleted `install_pwsh.sh`, `setup_profile_AllUsers.ps1`
- Deleted `.assets/provision/source.sh`; replaced with `gh_helpers.sh` (`gh_download_file`, `gh_login_user`)
- Removed dead code: `enable_strict_mode`, `find_file`, `install_github_release_user`, `gh_release_latest` (zero callers)
- `do-common` ps-module is now always installed as CurrentUser on all platforms
- `setup_common.sh` pwsh setup now runs on all platforms including WSL (previously skipped in WSL)
- Removed duplicated functions from `utils-install` (`Invoke-CommandRetry`, `Join-Str`, `Test-IsAdmin`, `Update-SessionEnvironmentPath`) and `utils-setup` (`ConvertFrom-PEM`, `ConvertTo-PEM`, `Get-Certificate`, `Show-LogContext`, `ConvertFrom-Cfg`, `ConvertTo-Cfg`, `Get-ArrayIndexMenu`, `Invoke-ExampleScriptSave`); WSL scripts now import `do-common`/`psm-windows` directly
- Back-ported `ConvertFrom-Cfg`/`ConvertTo-Cfg` improvements (header comment preservation, `IDictionary` param type) to `do-common`
- GitHub repo cloning (`gh.sh`) now prefers SSH over HTTPS when an SSH key is available
- `apt-get dist-upgrade` quieted with `-qq`/`-qqy` flags in `upgrade_system.sh`
- `check_changelog` hook now validates heading structure: `## [Unreleased]` must be first, tagged headings must use pure semver without `v` prefix, dates must be valid and in reverse chronological order

### Fixed

- Redundant ps-modules re-clone removed from `linux_setup.sh` (repo is guaranteed to exist after `nix/setup.sh` completes)
- `Write-Warning` output captured into `$cloned` variable in `setup_common.sh` suppressed via `-WarningAction SilentlyContinue`
- `install_record.sh` now sources the nix profile if `jq` is not in PATH, fixing broken `install.json` (missing scopes/mode/version) when called from non-login shells (e.g. `wsl_setup.ps1` `clean` block)
- `Get-LogLine` in `do-common` fixed to use its own `$LogContext` parameter instead of leaking `$ctx` from caller scope
- SSH key title in `gh.sh` restored to `uname -n` format (hostname only)
- `install_record.sh` version detection on WSL: `wsl_setup.ps1` now resolves version on the Windows host and passes it via `_IR_VERSION`, avoiding `safe.directory` and PATH issues inside `bash -c`

## [1.0.0] - 2026-04-25

### Added

- Nix-based cross-platform setup with scope system (`nix/setup.sh`)
- Declarative `nx` CLI for bash and PowerShell (`aliases_nix.sh`, `_aliases_nix.ps1`)
- `nx` standalone CLI extracted to `.assets/lib/nx.sh`
- Installation provenance record (`~/.config/dev-env/install.json`, viewed via `nx version`)
- Managed block pattern for shell profile injection (`manage_block`)
- Managed env block for cert env vars and local PATH (`env_block.sh`)
- Shared CA bundle builder and VS Code Server cert setup (`certs.sh`)
- Explicit upgrade semantics (`--upgrade` flag, `nx upgrade`)
- Scope dependency resolution and validation (`scopes.sh`, `scopes.json`)
- Scope-name completions for bash and PowerShell
- Oh-my-posh and starship prompt integration with mutual exclusivity
- Linux CI workflow (daemon + no-daemon + tarball matrix)
- macOS CI workflow (Determinate installer)
- Release pipeline with tarball builder, SBOM, cosign signing (`release.yml`)
- Uninstaller with env-only mode and `--dry-run` preview (`nix/uninstall.sh`)
- BATS and Pester unit testing with pre-commit hooks
- BSD sed lint enforcement in pre-commit hook (`check_bash32`)
- CHANGELOG enforcement pre-commit hook (`check_changelog`)
- `NIX_ENV_VERSION` and `NIX_ENV_SCOPES` environment variable exports
- `VERSION` file fallback for tarball installs (no `.git` directory)
- ARCHITECTURE.md with file classification, call tree, and design decisions
- Corporate proxy documentation (`docs/proxy.md`)
- mkdocs documentation site (architecture, enterprise readiness, quality standards, proxy, releasing, customization)
- `nx pin set <rev>`, `nx pin show`, `nx pin rm` for nixpkgs revision pinning
- `--allow-unfree` flag for enabling unfree packages in `config.nix`
- `nx doctor` health checks (10 checks including version-skew detection, `--json` output)
- `# bins:` comments in scope `.nix` files as single source of truth for expected binaries
- Pre-setup and post-setup hook directories (`~/.config/nix-env/hooks/`)
- Overlay directory for local customization (`~/.config/nix-env/local/` or `$NIX_ENV_OVERLAY_DIR`)
- `nx overlay list` and `nx overlay status` commands
- `nx scope add <name>` for creating custom overlay scopes
- SUPPORT.md with platform support matrix

### Changed

- Removed legacy system-scoped installation layer (50+ `install_*.sh` scripts replaced by Nix scopes)
- Removed Vagrant infrastructure (hyperv, libvirt, virtualbox)
- Moved `scripts_egsave.ps1` from repo root to `.assets/scripts/scripts_egsave.ps1`
- Moved `build_release.sh` from `scripts/` to `.assets/tools/`
- Release tarball now includes `.assets/scripts/` and `.assets/check/` directories
- Unified scope/overlay UX: stripped `local_` prefix from scope names, merged overlay subcommands

### Fixed

- BSD sed grouped-command violations across all nix-path scripts
- Bash 3.2 compatibility (no mapfile, no associative arrays, no namerefs)
- Uninstaller cleanup for env-only and full removal modes
- Probe-first CA bundle handling (only build bundle when MITM proxy detected)
- `_io_nix_eval` path interpolation hardened via `builtins.getEnv` (no injection surface)
