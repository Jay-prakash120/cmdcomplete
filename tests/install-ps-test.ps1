# Installs via install.ps1 into a throwaway USERPROFILE. Windows only.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tmp = Join-Path $env:TEMP ("cmdcomplete-ps-test-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmp | Out-Null

function Fail($msg) {
    Write-Host "install-ps-test: FAIL $msg"
    exit 1
}

try {
    $env:USERPROFILE = $tmp
    $env:CMDCOMPLETE_BASHRC = Join-Path $tmp '.bashrc'
    $env:CMDCOMPLETE_RAW = ([System.Uri]::new($root + '\')).AbsoluteUri
    $env:CMDCOMPLETE_SKIP_FZF_INSTALL = '1'
    $env:CMDCOMPLETE_YES = '1'

    $install = Join-Path $root 'install.ps1'
    if (!(Test-Path $install)) { Fail 'install.ps1 missing' }

    $exe = (Get-Process -Id $PID).Path
    $outPath = Join-Path $tmp 'out.txt'
    & $exe -NoProfile -ExecutionPolicy Bypass -File $install *>$outPath
    if ($LASTEXITCODE -ne 0) { Fail "installer exited $LASTEXITCODE`: $(Get-Content $outPath -Raw)" }
    $out = Get-Content $outPath -Raw
    if ($out -notmatch '\[100%\]') { Fail '100% progress missing' }
    if ($out -notmatch 'Quick tip') { Fail 'quick tip missing' }
    if ($out -notmatch 'Git Bash') { Fail 'quick tip does not mention Git Bash' }

    $script = Join-Path $tmp '.cmdcomplete\cmdcomplete.bash'
    if (!(Test-Path $script)) { Fail 'cmdcomplete.bash not installed' }
    $list = Join-Path $tmp '.cmdcomplete\command_list.txt'
    if (!(Test-Path $list)) { Fail 'command_list.txt not seeded' }
    $bashrc = Get-Content (Join-Path $tmp '.bashrc') -Raw
    if ($bashrc -notmatch '>>> cmdcomplete >>>') { Fail 'bashrc block missing' }

    # Re-running upgrades without duplicating the block or clobbering the list.
    Set-Content $list 'my own command'
    $out2Path = Join-Path $tmp 'out2.txt'
    & $exe -NoProfile -ExecutionPolicy Bypass -File $install *>$out2Path
    if ($LASTEXITCODE -ne 0) { Fail "second install exited $LASTEXITCODE" }
    $bashrc = Get-Content (Join-Path $tmp '.bashrc') -Raw
    $count = ([regex]::Matches($bashrc, '>>> cmdcomplete >>>')).Count
    if ($count -ne 1) { Fail "bashrc block duplicated ($count copies)" }
    if ((Get-Content $list -Raw).Trim() -ne 'my own command') { Fail 'command_list.txt was overwritten' }

    Write-Host 'install-ps-test: ok'
}
finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
