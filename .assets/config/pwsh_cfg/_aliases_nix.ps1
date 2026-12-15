#region common aliases
function cd.. { Set-Location ../ }
function .. { Set-Location ../ }
function ... { Set-Location ../../ }
function .... { Set-Location ../../../ }
function la { Get-ChildItem @args -Force }

Set-Alias -Name c -Value Clear-Host
Set-Alias -Name type -Value Get-Command
#endregion

#region platform aliases
if ($IsLinux) {
    if ($env:DISTRO_FAMILY -eq 'alpine') {
        function bsh { & /usr/bin/env -i ash --noprofile --norc }
        function ls { & /usr/bin/env ls -h --color=auto --group-directories-first @args }
    } else {
        function bsh { & /usr/bin/env -i bash --noprofile --norc }
        function ip { $input | & /usr/bin/env ip --color=auto @args }
        function ls { & /usr/bin/env ls -h --color=auto --group-directories-first --time-style=long-iso @args }
    }
} elseif ($IsMacOS) {
    function bsh { & /usr/bin/env -i bash --noprofile --norc }
}
function grep { $input | & /usr/bin/env grep --ignore-case --color=auto @args }
function less { $input | & /usr/bin/env less -FRXc @args }
function mkdir { & /usr/bin/env mkdir -pv @args }
function mv { & /usr/bin/env mv -iv @args }
function nano { & /usr/bin/env nano -W @args }
function tree { & /usr/bin/env tree -C @args }
function wget { & /usr/bin/env wget -c @args }

Set-Alias -Name rd -Value rmdir
Set-Alias -Name vi -Value vim
#endregion

#region dev tool aliases
$_nb = "$HOME/.nix-profile/bin"

if (Test-Path "$_nb/eza" -PathType Leaf) {
    function eza { & /usr/bin/env eza -g --color=auto --time-style=long-iso --group-directories-first --color-scale=all --git-repos @args }
    function l { eza -1 @args }
    function lsa { eza -a @args }
    function ll { eza -lah @args }
    function lt { eza -Th @args }
    function lta { eza -aTh --git-ignore @args }
    function ltd { eza -DTh @args }
    function ltad { eza -aDTh --git-ignore @args }
    function llt { eza -lTh @args }
    function llta { eza -laTh --git-ignore @args }
} else {
    function l { ls -1 @args }
    function lsa { ls -a @args }
    function ll { ls -lah @args }
}
if (Test-Path "$_nb/rg" -PathType Leaf) {
    function rg { $input | & /usr/bin/env rg --ignore-case @args }
}
if (Test-Path "$_nb/bat" -PathType Leaf) {
    function batp { $input | & /usr/bin/env bat -pP @args }
}
if (Test-Path "$_nb/fastfetch" -PathType Leaf) {
    Set-Alias -Name ff -Value fastfetch
}
if (Test-Path "$_nb/pwsh" -PathType Leaf) {
    function p { & /usr/bin/env pwsh -NoProfileLoadTime @args }
}
if (Test-Path "$_nb/kubecolor" -PathType Leaf) {
    Set-Alias -Name kubectl -Value kubecolor
}
# Toggle the kubernetes context segment in the prompt (oh-my-posh only). Flips
# the segment on/off for the current session; applies on the next prompt render.
# Matches the 'k8s' segment alias in .assets/config/omp_cfg/*.omp.json and the
# bash/zsh `ktog` in .assets/config/shell_cfg/aliases_kubectl.sh. Repo-scoped
# here (not in the vendored aliases-kubectl module, which `nx update` overwrites
# from upstream ps-modules) because it needs oh-my-posh. Gated on POSH_SESSION_ID,
# which oh-my-posh's shell init sets only when it is the active prompt (a bare
# binary check would pass under starship too). See .claude/rules/cross-shell-parity.md.
function ktog {
    if ($env:POSH_SESSION_ID -and (Get-Command oh-my-posh -CommandType Application -ErrorAction SilentlyContinue)) {
        oh-my-posh toggle k8s
    } else {
        Write-Error 'ktog needs oh-my-posh as the active prompt.'
    }
}

Remove-Variable _nb
#endregion

#region PowerShell profile management helpers
function _NxShortPath([string]$Path) {
    $Path.Replace([Environment]::GetFolderPath('UserProfile'), '~')
}

function _NxProfileHelp {
    Write-Host @"
Usage: nx profile <command>

Commands:
  doctor          Check PowerShell profile health
  regenerate      Regenerate managed regions in PowerShell profile
  uninstall       Remove managed regions from PowerShell profile
  help            Show this help
"@
}

function _NxUpdateProfileRegion {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$RegionName,
        [string[]]$Content
    )
    $startTag = "#region $RegionName"
    $endTag = '#endregion'
    $startIdx = ($Lines | Select-String $startTag -SimpleMatch).LineNumber
    if ($startIdx) {
        $endIdx = ($Lines | Select-String $endTag -SimpleMatch |
            Where-Object LineNumber -GE $startIdx | Select-Object -First 1).LineNumber
        if ($endIdx) {
            $existing = $Lines[($startIdx - 1)..($endIdx - 1)] -join "`n"
            if ($existing -eq ($Content -join "`n")) {
                return $false
            }
            $removeFrom = $startIdx - 1
            while ($removeFrom -gt 0 -and [string]::IsNullOrWhiteSpace($Lines[$removeFrom - 1])) {
                $removeFrom--
            }
            $Lines.RemoveRange($removeFrom, $endIdx - $removeFrom)
            $Lines.Add('')
            $Lines.AddRange([string[]]$Content)
            return $true
        }
    }
    $Lines.Add('')
    $Lines.AddRange([string[]]$Content)
    return $true
}

function _NxRemoveProfileRegion {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$RegionName
    )
    $startTag = "#region $RegionName"
    $endTag = '#endregion'
    $startIdx = $null
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i].TrimEnd() -eq $startTag) { $startIdx = $i; break }
    }
    if ($null -eq $startIdx) { return $false }
    $endIdx = $null
    for ($i = $startIdx + 1; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i].TrimEnd() -eq $endTag) { $endIdx = $i; break }
    }
    if ($null -eq $endIdx) { return $false }
    $removeFrom = $startIdx
    while ($removeFrom -gt 0 -and [string]::IsNullOrWhiteSpace($Lines[$removeFrom - 1])) {
        $removeFrom--
    }
    $Lines.RemoveRange($removeFrom, $endIdx - $removeFrom + 1)
    return $true
}

function _NxProfileRegenerate {
    $nixBin = [IO.Path]::Combine([Environment]::GetFolderPath('UserProfile'), '.nix-profile/bin')
    $envDir = [IO.Path]::Combine([Environment]::GetFolderPath('UserProfile'), '.config/nix-env')

    # --- CurrentUserAllHosts profile ---
    $profilePath = $PROFILE.CurrentUserAllHosts
    $shortPath = _NxShortPath $profilePath
    Write-Host "`e[96mRegenerating $shortPath`e[0m"
    $profileDir = [IO.Path]::GetDirectoryName($profilePath)
    if (-not [IO.Directory]::Exists($profileDir)) {
        [IO.Directory]::CreateDirectory($profileDir) | Out-Null
    }
    $profileContent = [System.Collections.Generic.List[string]]::new()
    if ([IO.File]::Exists($profilePath)) {
        $profileContent.AddRange([IO.File]::ReadAllLines($profilePath))
    }

    # Migration: remove old region names (before nix: prefix convention)
    foreach ($oldRegion in @('base', 'nix', 'oh-my-posh', 'starship', 'uv', 'local-path')) {
        if (_NxRemoveProfileRegion -Lines $profileContent -RegionName $oldRegion) {
            Write-Host "`e[33m  migrated old region '$oldRegion'`e[0m"
        }
    }

    # -- nix:base - profile dot-source ---
    $baseRegion = [string[]]@(
        '#region nix:base'
        'if (Test-Path "$HOME/.config/nix-env/profile_base.ps1" -PathType Leaf) { . "$HOME/.config/nix-env/profile_base.ps1" }'
        '#endregion'
    )
    if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:base' -Content $baseRegion) {
        Write-Host "`e[32m  updated nix:base`e[0m"
    }

    # -- nix:path - nix PATH ---
    # nix-installed pwsh has no /etc/profile.d/ integration (system pwsh does),
    # so two PowerShell user dirs never land on PATH on their own. Append both:
    #   - Scripts: where Install-PSResource -Type Script lands .ps1 files; needed
    #     for them to be invokable as commands.
    #   - Modules: PSResourceGet's "ScriptPATHWarning" check (incorrectly) probes
    #     this path on Linux. Adding it silences a noisy WARNING on every install.
    $nixRegion = [string[]]@(
        '#region nix:path'
        'foreach ($nixPath in @(''/nix/var/nix/profiles/default/bin'', [IO.Path]::Combine([Environment]::GetFolderPath(''UserProfile''), ''.nix-profile/bin''))) {'
        '    if ([IO.Directory]::Exists($nixPath) -and $nixPath -notin $env:PATH.Split([IO.Path]::PathSeparator)) {'
        '        [Environment]::SetEnvironmentVariable(''PATH'', [string]::Join([IO.Path]::PathSeparator, $nixPath, $env:PATH))'
        '    }'
        '}'
        '# Keep ~/.local/bin ahead of ~/.nix-profile/bin so user-managed shims (e.g.'
        '# the kubectl version symlink from Set-KubectlLocal) shadow the nix package.'
        '# The base profile prepends ~/.local/bin, but the nix:path prepend above then'
        '# lands ~/.nix-profile/bin in front of it. bash/zsh avoid this because the'
        '# login shell pre-populates ~/.nix-profile/bin, so their idempotent PATH guard'
        '# skips re-prepending it ahead of ~/.local/bin; PowerShell has no login hook,'
        '# so re-front ~/.local/bin here. See .claude/rules/cross-shell-parity.md.'
        '$localBin = [IO.Path]::Combine([Environment]::GetFolderPath(''UserProfile''), ''.local'', ''bin'')'
        'if ([IO.Directory]::Exists($localBin)) {'
        '    $parts = [System.Collections.Generic.List[string]]$env:PATH.Split([IO.Path]::PathSeparator)'
        '    [void]$parts.Remove($localBin)'
        '    $parts.Insert(0, $localBin)'
        '    [Environment]::SetEnvironmentVariable(''PATH'', [string]::Join([IO.Path]::PathSeparator, $parts))'
        '}'
        'foreach ($psUserDir in @(''.local/share/powershell/Scripts'', ''.local/share/powershell/Modules'')) {'
        '    $abs = [IO.Path]::Combine([Environment]::GetFolderPath(''UserProfile''), $psUserDir)'
        '    if ([IO.Directory]::Exists($abs) -and $abs -notin $env:PATH.Split([IO.Path]::PathSeparator)) {'
        '        [Environment]::SetEnvironmentVariable(''PATH'', [string]::Join([IO.Path]::PathSeparator, $env:PATH, $abs))'
        '    }'
        '}'
        '#endregion'
    )
    if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:path' -Content $nixRegion) {
        Write-Host "`e[32m  updated nix:path`e[0m"
    }

    # -- nix:locale - silence nix-glibc "can't set the locale" warnings ---
    # Mirrors the bash/zsh `# :locale` block in _nx_render_env_block. The
    # branches are MUTUALLY EXCLUSIVE - LOCPATH disables nix-glibc's
    # archive lookup, so we set LOCPATH only on per-directory distros
    # (Fedora, Alpine, minimal Ubuntu) and LOCALE_ARCHIVE/_2_27 only on
    # bundled-archive distros (Debian, RHEL, Ubuntu with `locales` apt
    # package). Setting both reproduces the v1.10.3 Debian-13 wipe shape:
    # LOCPATH wins, archive ignored, warning persists.
    # Native Windows pwsh has neither path; both branches fail silently.
    $localeRegion = [string[]]@(
        '#region nix:locale'
        'if ([IO.File]::Exists(''/usr/lib/locale/locale-archive'')) {'
        '    $env:LOCALE_ARCHIVE = ''/usr/lib/locale/locale-archive'''
        '    $env:LOCALE_ARCHIVE_2_27 = ''/usr/lib/locale/locale-archive'''
        '} elseif ([IO.Directory]::Exists(''/usr/lib/locale'')) {'
        '    $env:LOCPATH = ''/usr/lib/locale'''
        '}'
        '#endregion'
    )
    if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:locale' -Content $localeRegion) {
        Write-Host "`e[32m  updated nix:locale`e[0m"
    }

    # -- nix:certs - cert env vars for nix tools and corp-network HTTPS ---
    # Mirrors the bash/zsh `# :certs` block in _nx_render_env_block (cross-shell
    # parity rule). Bash side gates on ca-bundle.crt for the bundle vars and on
    # ca-custom.crt for NODE_EXTRA_CA_CERTS; pwsh evaluates Test-Path at
    # profile-load time so the same gates apply per-shell-start.
    $caBundlePath = [IO.Path]::Combine([Environment]::GetFolderPath('UserProfile'), '.config/certs/ca-bundle.crt')
    $caCustomPath = [IO.Path]::Combine([Environment]::GetFolderPath('UserProfile'), '.config/certs/ca-custom.crt')
    if ([IO.File]::Exists($caBundlePath) -or [IO.File]::Exists($caCustomPath)) {
        $certsRegion = [string[]]@(
            '#region nix:certs'
            '$caBundlePath = [IO.Path]::Combine([Environment]::GetFolderPath(''UserProfile''), ''.config/certs/ca-bundle.crt'')'
            '$caCustomPath = [IO.Path]::Combine([Environment]::GetFolderPath(''UserProfile''), ''.config/certs/ca-custom.crt'')'
            'if ([IO.File]::Exists($caCustomPath)) {'
            '    $env:NODE_EXTRA_CA_CERTS = $caCustomPath'
            '}'
            'if ([IO.File]::Exists($caBundlePath)) {'
            '    $env:NIX_SSL_CERT_FILE = $caBundlePath'
            '    $env:REQUESTS_CA_BUNDLE = $caBundlePath'
            '    $env:SSL_CERT_FILE = $caBundlePath'
            '    # CURL_CA_BUNDLE / PIP_CERT / AWS_CA_BUNDLE complement REQUESTS_CA_BUNDLE'
            '    # for tools that read their own env var (curl, pip, AWS SDKs/CLI).'
            '    $env:CURL_CA_BUNDLE = $caBundlePath'
            '    $env:PIP_CERT = $caBundlePath'
            '    $env:AWS_CA_BUNDLE = $caBundlePath'
            '    # gcloud predicate accepts the tarball install at $HOME/google-cloud-sdk'
            '    # or any nix-profile / system gcloud on PATH.'
            '    if ((Test-Path "$HOME/google-cloud-sdk/bin/gcloud" -PathType Leaf) -or (Get-Command gcloud -ErrorAction SilentlyContinue)) {'
            '        $env:CLOUDSDK_CORE_CUSTOM_CA_CERTS_FILE = $caBundlePath'
            '    }'
            '}'
            '#endregion'
        )
        if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:certs' -Content $certsRegion) {
            Write-Host "`e[32m  updated nix:certs`e[0m"
        }
    }

    # -- nix:starship - starship prompt ---
    $nixBinStarship = [IO.Path]::Combine($nixBin, 'starship')
    if ([IO.File]::Exists($nixBinStarship)) {
        $starshipRegion = [string[]]@(
            '#region nix:starship'
            'if (Test-Path "$HOME/.nix-profile/bin/starship" -PathType Leaf) { (& "$HOME/.nix-profile/bin/starship" init powershell) | Out-String | Invoke-Expression }'
            '#endregion'
        )
        if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:starship' -Content $starshipRegion) {
            Write-Host "`e[32m  updated nix:starship`e[0m"
        }
    }

    # -- nix:oh-my-posh - oh-my-posh prompt ---
    $nixBinOmp = [IO.Path]::Combine($nixBin, 'oh-my-posh')
    $ompTheme = [IO.Path]::Combine($envDir, 'omp/theme.omp.json')
    if ([IO.File]::Exists($nixBinOmp) -and [IO.File]::Exists($ompTheme)) {
        $ompRegion = [string[]]@(
            '#region nix:oh-my-posh'
            'if (Test-Path "$HOME/.nix-profile/bin/oh-my-posh" -PathType Leaf) {'
            '    (& "$HOME/.nix-profile/bin/oh-my-posh" init pwsh --config "$HOME/.config/nix-env/omp/theme.omp.json") | Out-String | Invoke-Expression'
            '    [Environment]::SetEnvironmentVariable(''VIRTUAL_ENV_DISABLE_PROMPT'', $true)'
            '}'
            '#endregion'
        )
        if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:oh-my-posh' -Content $ompRegion) {
            Write-Host "`e[32m  updated nix:oh-my-posh`e[0m"
        }
    }

    # -- nix:uv - uv / uvx completion ---
    $nixBinUv = [IO.Path]::Combine($nixBin, 'uv')
    if ([IO.File]::Exists($nixBinUv)) {
        $uvRegion = [string[]]@(
            '#region nix:uv'
            'if (Test-Path "$HOME/.nix-profile/bin/uv" -PathType Leaf) {'
            '    $env:UV_SYSTEM_CERTS = ''true'''
            '    (& "$HOME/.nix-profile/bin/uv" generate-shell-completion powershell) | Out-String | Invoke-Expression'
            '    (& "$HOME/.nix-profile/bin/uvx" --generate-shell-completion powershell) | Out-String | Invoke-Expression'
            '}'
            '#endregion'
        )
        if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:uv' -Content $uvRegion) {
            Write-Host "`e[32m  updated nix:uv`e[0m"
        }
    }

    # -- nix:fnm - fnm node version manager ---
    # nix installs fnm; fnm owns the runtime. The eval line wires `fnm env` so
    # node/npm land on PATH and per-project `.nvmrc` switching activates on cd.
    # XDG_RUNTIME_DIR self-heal mirrors the bash/zsh block in nx_profile.sh:
    # fnm writes its multishell symlink to $XDG_RUNTIME_DIR/fnm_multishells and
    # crashes if the parent is missing. WSL bash entry skips pam_systemd, and
    # rootless containers (Coder) lack logind, so /run/user/$UID may not exist.
    # The fix reaches child processes such as fnm, not pwsh itself: .NET on Unix
    # reads the environment it started with for its named mutexes (PSReadLine
    # history), so a missing dir still crashes pwsh launched directly. That is
    # fixed at the source (linger in wsl_setup, `nx doctor` runtime_dir check).
    # Native Windows pwsh has $env:XDG_RUNTIME_DIR unset, so the inner block is
    # skipped and `id -u` (Linux/macOS-only) never runs.
    $nixBinFnm = [IO.Path]::Combine($nixBin, 'fnm')
    if ([IO.File]::Exists($nixBinFnm)) {
        $fnmRegion = [string[]]@(
            '#region nix:fnm'
            'if (Test-Path "$HOME/.nix-profile/bin/fnm" -PathType Leaf) {'
            '    if ($env:XDG_RUNTIME_DIR -and -not (Test-Path $env:XDG_RUNTIME_DIR -PathType Container)) {'
            '        $env:XDG_RUNTIME_DIR = "/tmp/runtime-$(id -u)"'
            '        New-Item -ItemType Directory -Path $env:XDG_RUNTIME_DIR -Force | Out-Null'
            '        chmod 700 $env:XDG_RUNTIME_DIR 2>$null'
            '    }'
            '    (& "$HOME/.nix-profile/bin/fnm" env --use-on-cd --shell power-shell) | Out-String | Invoke-Expression'
            '}'
            '#endregion'
        )
        if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:fnm' -Content $fnmRegion) {
            Write-Host "`e[32m  updated nix:fnm`e[0m"
        }
    }

    # -- nix:playwright - nix-built Playwright browsers ---
    # Mirrors the bash/zsh :playwright block, which disappears with the scope,
    # so the region is dropped once the directory is gone. The scope installs
    # nothing on macOS and native Windows pwsh has no nix profile, so on both
    # the region is never written.
    $pwBrowsers = [IO.Path]::Combine([Environment]::GetFolderPath('UserProfile'), '.nix-profile/share/playwright-browsers')
    if ([IO.Directory]::Exists($pwBrowsers)) {
        $playwrightRegion = [string[]]@(
            '#region nix:playwright'
            'if (Test-Path "$HOME/.nix-profile/share/playwright-browsers" -PathType Container) {'
            '    $env:PLAYWRIGHT_BROWSERS_PATH = "$HOME/.nix-profile/share/playwright-browsers"'
            '    $env:PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = ''true'''
            '}'
            '#endregion'
        )
        if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:playwright' -Content $playwrightRegion) {
            Write-Host "`e[32m  updated nix:playwright`e[0m"
        }
    } elseif (_NxRemoveProfileRegion -Lines $profileContent -RegionName 'nix:playwright') {
        Write-Host "`e[32m  removed nix:playwright`e[0m"
    }

    # -- nix:gcloud - Google Cloud CLI (tarball install at $HOME/google-cloud-sdk) ---
    # Mirrors the bash/zsh :gcloud env-block section. gcloud is installed via
    # the official tarball (not Nix) so `gcloud components install` works
    # natively. On Windows-native pwsh the predicate is false (envy-nx
    # provisions inside WSL, not on the host) - guard naturally degrades.
    # gcloud ships no first-class pwsh completer; PATH-prepend only.
    $gcloudBin = [IO.Path]::Combine([Environment]::GetFolderPath('UserProfile'), 'google-cloud-sdk/bin/gcloud')
    if ([IO.File]::Exists($gcloudBin)) {
        $gcloudRegion = [string[]]@(
            '#region nix:gcloud'
            '$gcloudBin = [IO.Path]::Combine([Environment]::GetFolderPath(''UserProfile''), ''google-cloud-sdk/bin'')'
            'if ([IO.Directory]::Exists($gcloudBin) -and $gcloudBin -notin $env:PATH.Split([IO.Path]::PathSeparator)) {'
            '    [Environment]::SetEnvironmentVariable(''PATH'', [string]::Join([IO.Path]::PathSeparator, $gcloudBin, $env:PATH))'
            '}'
            '#endregion'
        )
        if (_NxUpdateProfileRegion -Lines $profileContent -RegionName 'nix:gcloud' -Content $gcloudRegion) {
            Write-Host "`e[32m  updated nix:gcloud`e[0m"
        }
    }

    # Save CurrentUserAllHosts profile
    [IO.File]::WriteAllText(
        $profilePath,
        "$(($profileContent -join "`n").Trim())`n"
    )

    # --- kubectl completion - CurrentUserCurrentHost ---
    $kubectlBin = [IO.Path]::Combine($nixBin, 'kubectl')
    if ([IO.File]::Exists($kubectlBin)) {
        $kubectlProfilePath = $PROFILE.CurrentUserCurrentHost
        $kubectlContent = [System.Collections.Generic.List[string]]::new()
        if ([IO.File]::Exists($kubectlProfilePath)) {
            $kubectlContent.AddRange([IO.File]::ReadAllLines($kubectlProfilePath))
        }
        $kubectlShortPath = _NxShortPath $kubectlProfilePath
        # migration: remove old region name
        if (_NxRemoveProfileRegion -Lines $kubectlContent -RegionName 'kubectl completer') {
            Write-Host "`e[33m  migrated old region 'kubectl completer'`e[0m"
        }
        $kubectlRegion = [string[]]@(
            '#region nix:kubectl'
            (& $kubectlBin completion powershell) -join "`n"
            ''
            '# setup autocompletion for the k alias'
            'Set-Alias -Name k -Value kubectl'
            "Register-ArgumentCompleter -CommandName 'k' -ScriptBlock `${__kubectlCompleterBlock}"
            ''
            '# setup autocompletion for kubecolor'
            'if (Test-Path "$HOME/.nix-profile/bin/kubecolor" -PathType Leaf) {'
            '    Set-Alias -Name kubectl -Value kubecolor'
            "    Register-ArgumentCompleter -CommandName 'kubecolor' -ScriptBlock `${__kubectlCompleterBlock}"
            '}'
            '#endregion'
        )
        if (_NxUpdateProfileRegion -Lines $kubectlContent -RegionName 'nix:kubectl' -Content $kubectlRegion) {
            Write-Host "`e[96mRegenerating $kubectlShortPath`e[0m"
            Write-Host "`e[32m  updated nix:kubectl`e[0m"
            [IO.File]::WriteAllText(
                $kubectlProfilePath,
                "$(($kubectlContent -join "`n").Trim())`n"
            )
        }
    }

    Write-Host "`e[32mProfile regeneration complete`e[0m"
}

function _NxProfileDoctor {
    $ok = $true

    $profilePath = $PROFILE.CurrentUserAllHosts
    $shortPath = _NxShortPath $profilePath
    if (-not [IO.File]::Exists($profilePath)) {
        Write-Host "`e[33m[warn] no profile found at $shortPath`e[0m"
        return
    }
    Write-Host "`e[96mChecking $shortPath`e[0m"
    $content = [IO.File]::ReadAllText($profilePath)

    # Check for old region names that should have been migrated
    foreach ($oldRegion in @('base', 'nix', 'oh-my-posh', 'starship', 'uv', 'kubectl completer')) {
        if ($content -match "#region $([regex]::Escape($oldRegion))`r?`n") {
            Write-Host "`e[33m  [warn] old region '$oldRegion' found - run: nx profile migrate`e[0m"
            $ok = $false
        }
    }

    # Check for expected regions
    foreach ($region in @('nix:base', 'nix:path')) {
        if ($content -notmatch "#region $([regex]::Escape($region))`r?`n") {
            Write-Host "`e[33m  [warn] expected region '$region' not found - run: nx profile regenerate`e[0m"
            $ok = $false
        }
    }

    if ($ok) {
        Write-Host "`e[32m  [ok] profile looks healthy`e[0m"
    }
}

#endregion

function _NxProfileUninstall {
    # Remove all nix-managed regions from the user's PowerShell profiles.
    # Mirrors the bash `nx profile uninstall` (which removes the managed
    # blocks from .bashrc / .zshrc) - same surface, different file format.
    $profilePath = $PROFILE.CurrentUserAllHosts
    $shortPath = _NxShortPath $profilePath
    if ([IO.File]::Exists($profilePath)) {
        Write-Host "`e[96mCleaning $shortPath`e[0m"
        $content = [System.Collections.Generic.List[string]]::new(
            [IO.File]::ReadAllLines($profilePath)
        )
        foreach ($region in @('nix:base', 'nix:path', 'nix:locale', 'nix:certs',
                'nix:starship', 'nix:oh-my-posh', 'nix:uv', 'nix:fnm', 'nix:playwright', 'nix:gcloud',
                'local-path')) {
            _NxRemoveProfileRegion -Lines $content -RegionName $region | Out-Null
        }
        [IO.File]::WriteAllText($profilePath, "$(($content -join "`n").Trim())`n")
        Write-Host "`e[32m  removed managed regions`e[0m"
    }
    $kubectlProfilePath = $PROFILE.CurrentUserCurrentHost
    $kubectlShortPath = _NxShortPath $kubectlProfilePath
    if ([IO.File]::Exists($kubectlProfilePath)) {
        $kContent = [System.Collections.Generic.List[string]]::new(
            [IO.File]::ReadAllLines($kubectlProfilePath)
        )
        if (_NxRemoveProfileRegion -Lines $kContent -RegionName 'nix:kubectl') {
            Write-Host "`e[96mCleaning $kubectlShortPath`e[0m"
            [IO.File]::WriteAllText($kubectlProfilePath, "$(($kContent -join "`n").Trim())`n")
            Write-Host "`e[32m  removed nix:kubectl`e[0m"
        }
    }
    Write-Host "`e[32mProfile regions removed`e[0m"
}

#region nix package management wrapper (apt/brew-like UX)
function nx {
    # Profile commands are handled natively in PowerShell. -h/--help goes to
    # nx.sh instead, which prints the generated per-command help.
    $wantsHelp = $args -contains '-h' -or $args -contains '--help'
    if ($args.Count -ge 1 -and $args[0] -eq 'profile' -and -not $wantsHelp) {
        $subArgs = @()
        if ($args.Count -gt 1) { $subArgs = $args[1..($args.Count - 1)] }
        $subCmd = if ($subArgs.Count -gt 0) { $subArgs[0] } else { 'help' }
        switch ($subCmd) {
                                    #region nx:dispatch (regenerate: python3 -m tests.hooks.gen_nx_completions)
            'doctor' { _NxProfileDoctor }
            'regenerate' { _NxProfileRegenerate }
            'uninstall' { _NxProfileUninstall }
            'help' { _NxProfileHelp }
            #endregion nx:dispatch
            default { _NxProfileHelp }
        }
        return
    }

    $nxScript = $null
    foreach ($c in @(
        [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../.assets/lib/nx.sh')),
        [IO.Path]::Combine([Environment]::GetFolderPath('UserProfile'), '.config/nix-env/nx.sh')
    )) {
        if ([IO.File]::Exists($c)) { $nxScript = $c; break }
    }
    if (-not $nxScript) {
        Write-Host "`e[31mnx.sh not found`e[0m"
        return
    }
    & bash $nxScript @args
}

#region nx-completer (generated from .assets/lib/nx_surface.json - regenerate with: python3 -m tests.hooks.gen_nx_completions)
Register-ArgumentCompleter -CommandName nx -Native -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)
    $tokens = $commandAst.CommandElements
    $pos = $tokens.Count
    if ($wordToComplete) { $pos-- }

    $completions = switch ($pos) {
        1 { 'search', 'install', 'add', 'remove', 'uninstall', 'upgrade', 'update', 'rollback', 'list', 'ls', 'scope', 'overlay', 'pin', 'profile', 'setup', 'prompt', 'self', 'doctor', 'prune', 'gc', 'clean', 'version', 'help' }
        2 {
            if ($tokens[1].Value -eq 'scope') { 'list', 'show', 'tree', 'add', 'edit', 'remove', 'rm' }
            elseif ($tokens[1].Value -eq 'overlay') { 'add', 'remove', 'rm', 'update', 'browse' }
            elseif ($tokens[1].Value -eq 'pin') { 'set', 'remove', 'rm', 'show', 'help' }
            elseif ($tokens[1].Value -eq 'profile') { 'doctor', 'regenerate', 'uninstall', 'help' }
            elseif ($tokens[1].Value -eq 'prompt') { 'omp', 'starship', 'list', 'help' }
            elseif ($tokens[1].Value -eq 'self') { 'update', 'path', 'help' }
            elseif ($tokens[1].Value -in 'upgrade', 'update') {
                '--latest'
            }
            elseif ($tokens[1].Value -in 'setup') {
                '--az', '--bun', '--conda', '--docker', '--gcloud', '--k8s-base', '--k8s-dev', '--k8s-ext', '--nodejs', '--playwright', '--pwsh', '--python', '--rice', '--shell', '--terraform', '--zsh', '--all', '--latest', '--allow-unfree', '--unattended', '--skip-repo-update', '--update-modules', '--omp-theme', '--starship-theme', '--remove', '--overlay', '--help'
            }
            elseif ($tokens[1].Value -in 'doctor') {
                '--strict', '--json'
            }
            elseif ($tokens[1].Value -in 'remove', 'uninstall') {
                $pkgFile = "$HOME/.config/nix-env/packages.nix"
                                if (Test-Path $pkgFile) {
                                    (Get-Content $pkgFile) | ForEach-Object { if ($_ -match '^\s*"([^"]+)"') { $Matches[1] } }
                                }
            }
        }
        default {
            if ($tokens[1].Value -eq 'overlay' -and $tokens[2].Value -eq 'add') { '--ref', '--as', '--all' }
            elseif ($tokens[1].Value -eq 'overlay' -and $tokens[2].Value -eq 'browse') { '--ref' }
            elseif ($tokens[1].Value -eq 'profile' -and $tokens[2].Value -eq 'regenerate') { '--dry-run', '--shell' }
            elseif ($tokens[1].Value -eq 'self' -and $tokens[2].Value -eq 'update') { '--force' }
            elseif ($tokens[1].Value -in 'upgrade', 'update') {
                '--latest'
            }
            elseif ($tokens[1].Value -in 'setup') {
                $prev = $tokens[$pos - 1].Value
                switch ($prev) {
                    '--omp-theme' {
                        'base', 'nerd', 'nerdplain', 'powerline'
                    }
                    '--starship-theme' {
                        'base', 'nerd', 'omp_base', 'omp_nerd'
                    }
                    '--remove' {
                        $envDir = "$HOME/.config/nix-env"
                                        $cfgFile = "$envDir/config.nix"
                                        $scopeNames = @()
                                        if (Test-Path $cfgFile) {
                                            $inScopes = $false
                                            (Get-Content $cfgFile) | ForEach-Object {
                                                if ($_ -match 'scopes\s*=\s*\[') { $inScopes = $true }
                                                if ($inScopes -and $_ -match '^\s*"([^"]+)"') { $scopeNames += $Matches[1] -replace '^local_', '' }
                                                if ($inScopes -and $_ -match '\]') { $inScopes = $false }
                                            }
                                        }
                                        $scopesDir = "$envDir/scopes"
                                        if (Test-Path $scopesDir) {
                                            Get-ChildItem "$scopesDir/local_*.nix" -ErrorAction SilentlyContinue | ForEach-Object {
                                                $n = $_.BaseName -replace '^local_', ''
                                                if ($n -notin $scopeNames) { $scopeNames += $n }
                                            }
                                        }
                                        $scopeNames
                    }
                    default {
                        '--az', '--bun', '--conda', '--docker', '--gcloud', '--k8s-base', '--k8s-dev', '--k8s-ext', '--nodejs', '--playwright', '--pwsh', '--python', '--rice', '--shell', '--terraform', '--zsh', '--all', '--latest', '--allow-unfree', '--unattended', '--skip-repo-update', '--update-modules', '--omp-theme', '--starship-theme', '--remove', '--overlay', '--help'
                    }
                }
            }
            elseif ($tokens[1].Value -in 'doctor') {
                '--strict', '--json'
            }
            elseif ($tokens[1].Value -eq 'scope' -and $tokens[2].Value -in 'show') {
                $envDir = "$HOME/.config/nix-env"
                                $cfgFile = "$envDir/config.nix"
                                $scopeNames = @()
                                if (Test-Path $cfgFile) {
                                    $inScopes = $false
                                    (Get-Content $cfgFile) | ForEach-Object {
                                        if ($_ -match 'scopes\s*=\s*\[') { $inScopes = $true }
                                        if ($inScopes -and $_ -match '^\s*"([^"]+)"') { $scopeNames += $Matches[1] -replace '^local_', '' }
                                        if ($inScopes -and $_ -match '\]') { $inScopes = $false }
                                    }
                                }
                                $scopesDir = "$envDir/scopes"
                                if (Test-Path $scopesDir) {
                                    Get-ChildItem "$scopesDir/local_*.nix" -ErrorAction SilentlyContinue | ForEach-Object {
                                        $n = $_.BaseName -replace '^local_', ''
                                        if ($n -notin $scopeNames) { $scopeNames += $n }
                                    }
                                }
                                $scopeNames
            }
            elseif ($tokens[1].Value -eq 'scope' -and $tokens[2].Value -in 'edit') {
                $envDir = "$HOME/.config/nix-env"
                                $cfgFile = "$envDir/config.nix"
                                $scopeNames = @()
                                if (Test-Path $cfgFile) {
                                    $inScopes = $false
                                    (Get-Content $cfgFile) | ForEach-Object {
                                        if ($_ -match 'scopes\s*=\s*\[') { $inScopes = $true }
                                        if ($inScopes -and $_ -match '^\s*"([^"]+)"') { $scopeNames += $Matches[1] -replace '^local_', '' }
                                        if ($inScopes -and $_ -match '\]') { $inScopes = $false }
                                    }
                                }
                                $scopesDir = "$envDir/scopes"
                                if (Test-Path $scopesDir) {
                                    Get-ChildItem "$scopesDir/local_*.nix" -ErrorAction SilentlyContinue | ForEach-Object {
                                        $n = $_.BaseName -replace '^local_', ''
                                        if ($n -notin $scopeNames) { $scopeNames += $n }
                                    }
                                }
                                $scopeNames
            }
            elseif ($tokens[1].Value -eq 'scope' -and $tokens[2].Value -in 'remove', 'rm') {
                $envDir = "$HOME/.config/nix-env"
                                $cfgFile = "$envDir/config.nix"
                                $scopeNames = @()
                                if (Test-Path $cfgFile) {
                                    $inScopes = $false
                                    (Get-Content $cfgFile) | ForEach-Object {
                                        if ($_ -match 'scopes\s*=\s*\[') { $inScopes = $true }
                                        if ($inScopes -and $_ -match '^\s*"([^"]+)"') { $scopeNames += $Matches[1] -replace '^local_', '' }
                                        if ($inScopes -and $_ -match '\]') { $inScopes = $false }
                                    }
                                }
                                $scopesDir = "$envDir/scopes"
                                if (Test-Path $scopesDir) {
                                    Get-ChildItem "$scopesDir/local_*.nix" -ErrorAction SilentlyContinue | ForEach-Object {
                                        $n = $_.BaseName -replace '^local_', ''
                                        if ($n -notin $scopeNames) { $scopeNames += $n }
                                    }
                                }
                                $scopeNames
            }
            elseif ($tokens[1].Value -eq 'prompt' -and $tokens[2].Value -in 'omp') {
                'base', 'nerd', 'nerdplain', 'powerline'
            }
            elseif ($tokens[1].Value -eq 'prompt' -and $tokens[2].Value -in 'starship') {
                'base', 'nerd', 'omp_base', 'omp_nerd'
            }
            elseif ($tokens[1].Value -in 'remove', 'uninstall') {
                $pkgFile = "$HOME/.config/nix-env/packages.nix"
                                if (Test-Path $pkgFile) {
                                    (Get-Content $pkgFile) | ForEach-Object { if ($_ -match '^\s*"([^"]+)"') { $Matches[1] } }
                                }
            }
        }
    }
    if ($pos -ge 2 -and $wordToComplete -like '-*') {
        $completions = @($completions) + @('--help', '-h') | Select-Object -Unique
    }
    $completions | Where-Object { $_ -like "$wordToComplete*" } | ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
    }
}
#endregion nx-completer
#endregion
