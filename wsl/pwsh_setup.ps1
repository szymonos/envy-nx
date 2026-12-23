#Requires -PSEdition Desktop
#Requires -RunAsAdministrator
<#
.SYNOPSIS
Install PowerShell Core on the Windows host, if it is missing.
.EXAMPLE
wsl/pwsh_setup.ps1
# !Run below command on execution error.
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser

.NOTES
# :save script example
.assets/scripts/scripts_egsave.ps1 wsl/pwsh_setup.ps1
# :override the existing script example if exists
.assets/scripts/scripts_egsave.ps1 wsl/pwsh_setup.ps1 -Force
# :open the example script in VSCode
code -r (.assets/scripts/scripts_egsave.ps1 wsl/pwsh_setup.ps1 -WriteOutput)
#>

begin {
    $ErrorActionPreference = 'Stop'
}

process {
    if (Get-Command pwsh.exe -CommandType Application -ErrorAction SilentlyContinue) {
        Write-Host 'PowerShell Core is already installed.'
        return
    }

    Write-Host 'installing pwsh...' -ForegroundColor Cyan
    # Microsoft's installer script; -UseMSI does a machine-wide install that adds pwsh to the Machine PATH.
    # winget is not used because it is missing on Windows Server and some LTSC images.
    Invoke-Expression "& { $(Invoke-RestMethod 'https://aka.ms/install-powershell.ps1') } -UseMSI -Quiet"
}
