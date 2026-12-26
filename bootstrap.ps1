#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Use bootstrap.sh on macOS/Linux or WSL.' }
if (!(Get-Command winget -ErrorAction SilentlyContinue)) { throw 'Install App Installer (WinGet) first.' }

# Prompt until there is a value; Enter keeps the current one, if any.
function Read-GitSetting([string]$Key, [string]$Label) {
    $current = & git config --file $gitLocal --get $Key
    $prompt = if ($current) { "$Label [$current]" } else { $Label }
    do {
        $value = "$(Read-Host $prompt)".Trim()
        if (!$value) { $value = $current }
    } while (!$value)
    return $value
}

# Ask up front so the rest can run on its own. -WhatIf and unattended runs skip this.
$gitLocal = Join-Path ([Environment]::GetFolderPath('UserProfile')) '.gitconfig.local'
$identity = $null
if (!$WhatIfPreference -and ![Console]::IsInputRedirected -and (Get-Command git -ErrorAction SilentlyContinue)) {
    if ((Read-Host 'Configure your Git name and email in ~/.gitconfig.local? [y/N]') -match '^\s*y(es)?\s*$') {
        $identity = @{
            'user.name' = Read-GitSetting 'user.name' 'Your name'
            'user.email' = Read-GitSetting 'user.email' 'Your email'
        }
    }
}

$packages = @('vim.vim', 'Neovim.Neovim', 'BurntSushi.ripgrep.MSVC',
    'sharkdp.fd', 'Kitware.CMake', 'OpenJS.NodeJS.LTS', 'LLVM.LLVM',
    'tree-sitter.tree-sitter-cli')
foreach ($package in $packages) {
    if ($PSCmdlet.ShouldProcess($package, 'Install with WinGet')) {
        & winget list --id $package --exact --source winget --accept-source-agreements | Out-Null
        if ($LASTEXITCODE -eq 0) { continue }
        & winget install --id $package --exact --source winget --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -ne 0) { throw "WinGet failed for $package (exit $LASTEXITCODE)." }
    }
}

# Get-Command also finds broken shims, so actually run the tool to prove it works.
function Test-Tool([string]$Name) {
    try { & $Name --version *> $null; return ($LASTEXITCODE -eq 0) }
    catch { return $false }
}

if (!$WhatIfPreference) {
    # Include executable paths added by the installers in this process.
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
    if (!(Get-Command nvim -ErrorAction SilentlyContinue)) { throw 'Open a new PowerShell and rerun; Neovim is not yet on PATH.' }
    & nvim --headless -u NONE -i NONE '+lua os.exit(vim.fn.has("nvim-0.12") == 1 and 0 or 1)'
    if ($LASTEXITCODE -ne 0) { throw 'Neovim 0.12+ is required. Upgrade Neovim, then rerun.' }

    if (!(Test-Tool 'tree-sitter')) {
        # A leftover npm tree-sitter-cli (its binary download is blocked by default) can
        # shadow the winget one on PATH. Remove it and test again.
        if (Get-Command npm.cmd -ErrorAction SilentlyContinue) {
            & npm.cmd uninstall --global tree-sitter-cli *> $null
        }
        if (!(Test-Tool 'tree-sitter')) {
            throw 'tree-sitter does not run. Open a new PowerShell and rerun; check "Get-Command tree-sitter -All".'
        }
    }
}

& "$PSScriptRoot/install.ps1" -WhatIf:$WhatIfPreference
if ($identity) {
    foreach ($key in 'user.name', 'user.email') {
        & git config --file $gitLocal $key $identity[$key]
        if ($LASTEXITCODE -ne 0) { throw "Could not save $key in $gitLocal." }
    }
    Write-Host "Git identity saved: $($identity['user.name']) <$($identity['user.email'])>"
}
