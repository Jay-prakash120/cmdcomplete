# cmdcomplete installer for Windows (run from Command Prompt or PowerShell):
#
#   powershell -ExecutionPolicy Bypass -c "irm https://raw.githubusercontent.com/Jay-prakash120/cmdcomplete/main/install.ps1 | iex"
#
# Sets up the Git Bash integration: downloads cmdcomplete.bash and a starter
# list into %USERPROFILE%\.cmdcomplete, adds a marked block to the Git Bash
# ~/.bashrc, and auto-installs fzf (winget, scoop or choco) when missing.
#
# Options (when run as a file):  -Yes  -SkipFzfInstall
#
# Environment (same names as install.sh):
#   CMDCOMPLETE_HOME             install directory (default: %USERPROFILE%\.cmdcomplete)
#   CMDCOMPLETE_BASHRC           rc file to edit   (default: %USERPROFILE%\.bashrc)
#   CMDCOMPLETE_REPO             github owner/repo (default: Jay-prakash120/cmdcomplete)
#   CMDCOMPLETE_BRANCH           branch to download (default: main)
#   CMDCOMPLETE_RAW              override the raw URL base
#   CMDCOMPLETE_YES=1            same as -Yes (skip every prompt)
#   CMDCOMPLETE_SKIP_FZF_INSTALL=1  same as -SkipFzfInstall
#
# Re-running upgrades the script in place. command_list.txt is never overwritten.
param(
    [switch]$Yes,
    [switch]$SkipFzfInstall
)

function Step([int]$Pct, [string]$Msg) {
    $filled = [math]::Floor($Pct / 5)
    $empty = 20 - $filled
    Write-Host ("[{0,3}%] [{1}{2}] {3}" -f $Pct, ('#' * $filled), ('-' * $empty), $Msg)
}

function Warn($Msg) { Write-Host "  warning: $Msg" }

function Ask-YesNo([string]$Question, [bool]$DefaultYes = $true) {
    if ($script:NoPrompt) { return $DefaultYes }
    $suffix = if ($DefaultYes) { '[Y/n]' } else { '[y/N]' }
    while ($true) {
        $answer = (Read-Host "$Question $suffix").Trim().ToLower()
        if ($answer -eq '') { return $DefaultYes }
        if ($answer -eq 'y' -or $answer -eq 'yes') { return $true }
        if ($answer -eq 'n' -or $answer -eq 'no') { return $false }
    }
}

function Get-Download([string]$Url, [string]$Dest) {
    $name = Split-Path $Dest -Leaf
    Write-Host "  Downloading $name..."
    if ($Url -like 'file://*') {
        Copy-Item -LiteralPath ([System.Uri]$Url).LocalPath -Destination $Dest -Force
    } else {
        Invoke-WebRequest -Uri $Url -OutFile $Dest
    }
    $bytes = (Get-Item $Dest).Length
    Write-Host "  downloaded $name (100%, $bytes bytes)"
}

function To-PosixPath([string]$Path) {
    $p = $Path -replace '\\', '/'
    if ($p -match '^([A-Za-z]):/(.*)$') {
        $drive = $Matches[1].ToLower()
        $rest = $Matches[2]
        return "/$drive/$rest"
    }
    return $p
}

function Find-GitBash {
    $candidates = @(
        (Join-Path $env:ProgramFiles 'Git\bin\bash.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Git\bin\bash.exe')
    )
    if ($env:ProgramFiles -and "${env:ProgramFiles(x86)}") {
        $candidates += Join-Path "${env:ProgramFiles(x86)}" 'Git\bin\bash.exe'
    }
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path $candidate)) { return $candidate }
    }
    $git = Get-Command git -ErrorAction SilentlyContinue
    if ($git) {
        $candidate = Join-Path (Split-Path (Split-Path $git.Source -Parent) -Parent) 'bin\bash.exe'
        if (Test-Path $candidate) { return $candidate }
    }
    return $null
}

function Get-FzfManager {
    if (Get-Command winget -ErrorAction SilentlyContinue) { return 'winget' }
    if (Get-Command scoop -ErrorAction SilentlyContinue) { return 'scoop' }
    if (Get-Command choco -ErrorAction SilentlyContinue) { return 'choco' }
    return $null
}

function Refresh-Path {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ($machine -or $user) { $env:Path = "$machine;$user" }
}

function Install-Fzf([string]$Manager) {
    switch ($Manager) {
        'winget' { & winget install --id junegunn.fzf -e --accept-package-agreements --accept-source-agreements --silent }
        'scoop' { & scoop install fzf }
        'choco' { & choco install fzf -y }
        default { return $false }
    }
    return ($LASTEXITCODE -eq 0)
}

function Invoke-CmdcompleteInstaller {
    $repo = if ($env:CMDCOMPLETE_REPO) { $env:CMDCOMPLETE_REPO } else { 'Jay-prakash120/cmdcomplete' }
    $branch = if ($env:CMDCOMPLETE_BRANCH) { $env:CMDCOMPLETE_BRANCH } else { 'main' }
    $raw = if ($env:CMDCOMPLETE_RAW) { $env:CMDCOMPLETE_RAW } else { "https://raw.githubusercontent.com/$repo/$branch" }
    $raw = $raw.TrimEnd('/')

    $script:NoPrompt = $Yes.IsPresent -or ($env:CMDCOMPLETE_YES -eq '1') -or [Console]::IsInputRedirected
    $skipFzf = $SkipFzfInstall.IsPresent -or ($env:CMDCOMPLETE_SKIP_FZF_INSTALL -eq '1')

    $homeDir = if ($env:CMDCOMPLETE_HOME) { $env:CMDCOMPLETE_HOME } else { Join-Path $env:USERPROFILE '.cmdcomplete' }
    $scriptPath = Join-Path $homeDir 'cmdcomplete.bash'
    $listPath = Join-Path $homeDir 'command_list.txt'
    $bashrc = if ($env:CMDCOMPLETE_BASHRC) { $env:CMDCOMPLETE_BASHRC } else { Join-Path $env:USERPROFILE '.bashrc' }

    Write-Host '+----------------------------------------+'
    Write-Host '|  cmdcomplete installer                 |'
    Write-Host '|  Windows setup (Git Bash integration)  |'
    Write-Host '+----------------------------------------+'

    try {
        if (!(Ask-YesNo "Install cmdcomplete into $homeDir and update $bashrc?" $true)) {
            Write-Host ''
            Write-Host 'Cancelled - nothing changed.'
            return 0
        }

        Step 10 'Checking for Git Bash and fzf...'
        if (!(Find-GitBash)) {
            Warn 'Git Bash not found - install it from https://git-scm.com/download/win (the picker runs there).'
            Warn 'Continuing anyway; re-run this installer once Git Bash is installed.'
        }

        if (!(Get-Command fzf -ErrorAction SilentlyContinue)) {
            $manager = Get-FzfManager
            if ($skipFzf) {
                Warn 'fzf is not installed - skipping auto-install (CMDCOMPLETE_SKIP_FZF_INSTALL=1).'
                Warn 'install it manually: https://github.com/junegunn/fzf#installation'
            } elseif (!$manager) {
                Warn 'fzf is not installed - no supported package manager found (winget, scoop, choco).'
                Warn 'install it manually: https://github.com/junegunn/fzf#installation'
            } else {
                $doInstall = $false
                if ($script:NoPrompt) {
                    $doInstall = $true
                } elseif (Ask-YesNo "fzf is not installed. Install it now using $manager?" $true) {
                    $doInstall = $true
                }
                if ($doInstall) {
                    Write-Host "  Installing fzf with $manager..."
                    $ok = Install-Fzf $manager
                    Refresh-Path
                    if ($ok -and (Get-Command fzf -ErrorAction SilentlyContinue)) {
                        Write-Host "  installed fzf: $((Get-Command fzf).Source)"
                    } else {
                        Warn 'could not install fzf automatically.'
                        Warn 'install it manually: https://github.com/junegunn/fzf#installation'
                    }
                } else {
                    Warn 'fzf is not installed - the picker needs it.'
                    Warn 'install it manually: https://github.com/junegunn/fzf#installation'
                }
            }
        }

        New-Item -ItemType Directory -Force -Path $homeDir | Out-Null

        Step 30 "Installing $scriptPath..."
        Get-Download "$raw/cmdcomplete.bash" $scriptPath
        Write-Host "  installed $scriptPath"

        Step 50 'Preparing your command list...'
        if (Test-Path $listPath) {
            Write-Host "  kept existing $listPath"
        } else {
            Get-Download "$raw/example.command_list.txt" $listPath
            Write-Host "  created $listPath (edit it to add your commands)"
        }

        Step 75 "Updating $bashrc..."
        $bashrcDir = Split-Path $bashrc -Parent
        if ($bashrcDir) { New-Item -ItemType Directory -Force -Path $bashrcDir | Out-Null }
        $content = ''
        if (Test-Path $bashrc) { $content = Get-Content $bashrc -Raw }
        if ($null -eq $content) { $content = '' }
        $content = [regex]::Replace($content, '(?ms)^# >>> cmdcomplete >>>\r?\n.*?^# <<< cmdcomplete <<<\r?\n?', '')
        $content = $content.TrimEnd("`r", "`n")
        $posixScript = To-PosixPath $scriptPath
        $block = @"
# >>> cmdcomplete >>>
# Space on an empty prompt opens the saved-command picker (fzf).
[ -f "$posixScript" ] && . "$posixScript"
# <<< cmdcomplete <<<
"@
        $newContent = if ($content.Length -gt 0) { "$content`n`n$block`n" } else { "`n$block`n" }
        [System.IO.File]::WriteAllText($bashrc, $newContent, [System.Text.UTF8Encoding]::new($false))
        Write-Host "  updated $bashrc"

        Step 100 'Done.'
        Write-Host ''
        Write-Host 'Quick tip - use it instantly:'
        Write-Host '  Open Git Bash, then run: source ~/.bashrc'
        Write-Host '  Then press Space on an empty prompt to pick a command.'
        Write-Host '  Edit your list anytime:  cmdcomplete-edit'
        return 0
    } catch {
        Write-Host "error: $($_.Exception.Message)"
        return 1
    }
}

$exitCode = Invoke-CmdcompleteInstaller
