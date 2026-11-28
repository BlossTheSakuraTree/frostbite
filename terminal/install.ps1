$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot

function Step($text) { Write-Host "  * $text" -ForegroundColor Cyan }
function Done($text) { Write-Host "    $text" -ForegroundColor DarkGray }

function Place($source, $target) {
    $dir = Split-Path $target -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if ((Test-Path $target) -and -not (Test-Path "$target.before-frost")) {
        Copy-Item $target "$target.before-frost"
        Done "backed up old file to $target.before-frost"
    }
    Copy-Item (Join-Path $here $source) $target -Force
    Unblock-File $target
    Done "-> $target"
}

function Ask($question) {
    $a = Read-Host "  $question [y/N]"
    return ($a -match '^(y|yes)$')
}

Write-Host ''
Write-Host '  Frostbite terminal desktop' -ForegroundColor White
Write-Host ''

$frost = Join-Path $env:USERPROFILE '.config\frostbite'

Step 'Windows Terminal profiles + Frostbite colour scheme'
Place 'windows-terminal\frostbite.json' (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\Frostbite\frostbite.json')

Step 'Clock, music, snake and cava (open them from the Windows Terminal menu)'
Place 'clock\frost-clock.ps1'      (Join-Path $frost 'frost-clock.ps1')
Place 'cava\frost-cava.ps1'        (Join-Path $frost 'frost-cava.ps1')
Place 'music\frost-music.ps1'      (Join-Path $frost 'frost-music.ps1')
Place 'snake\frost-snake.ps1'      (Join-Path $frost 'frost-snake.ps1')

Step 'Window glide helper (smooth Alt+Shift+Arrow moves, runs in the background)'
$glideExe = Join-Path $frost 'frost-glide.exe'
try {
    Get-Process frost-glide -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Milliseconds 300
    if (Test-Path $glideExe) { Remove-Item $glideExe -Force }
    Add-Type -TypeDefinition (Get-Content (Join-Path $here 'glide\frost-glide.cs') -Raw) `
        -OutputAssembly $glideExe -OutputType WindowsApplication
    Done "-> $glideExe"
    Start-Process $glideExe
    Done 'started (GlazeWM starts it automatically from now on)'
} catch {
    Write-Host "    could not build the glide helper: $($_.Exception.Message)" -ForegroundColor Yellow
}

Step 'winfetch config (snowflake art)'
Place 'winfetch\config.ps1' (Join-Path $env:USERPROFILE '.config\winfetch\config.ps1')

Step 'cava config (ice gradient)'
Place 'cava\config' (Join-Path $env:USERPROFILE '.config\cava\config')

Step 'PowerShell profiles: winfetch on start, other fetch tools switched off'
$latin1 = [System.Text.Encoding]::GetEncoding(28591)
$docs = [Environment]::GetFolderPath('MyDocuments')
$mainProfiles = @(
    (Join-Path $docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1')
    (Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1')
)
$allProfiles = $mainProfiles + @(
    (Join-Path $docs 'WindowsPowerShell\profile.ps1')
    (Join-Path $docs 'PowerShell\profile.ps1')
    (Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\profile.ps1')
    (Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\Microsoft.PowerShell_profile.ps1')
    (Join-Path $env:ProgramFiles 'PowerShell\7\profile.ps1')
    (Join-Path $env:ProgramFiles 'PowerShell\7\Microsoft.PowerShell_profile.ps1')
)
$blockRx = '(?s)\r?\n?# >>> frostbite >>>.*?# <<< frostbite <<<\r?\n?'
$block = "`r`n# >>> frostbite >>>`r`nif (Get-Command winfetch -ErrorAction SilentlyContinue) { winfetch }`r`n# <<< frostbite <<<`r`n"
$manual = New-Object System.Collections.ArrayList

if (-not (Test-Path $mainProfiles[0])) { New-Item -ItemType File -Path $mainProfiles[0] -Force | Out-Null }

foreach ($pp in $allProfiles) {
    if (-not (Test-Path $pp)) { continue }
    $text = [System.IO.File]::ReadAllText($pp, $latin1)
    $orig = $text
    $text = [regex]::Replace($text, $blockRx, '')

    $hits = New-Object System.Collections.ArrayList
    $text = [regex]::Replace($text, '(?m)^.*$', {
        param($m)
        $line = $m.Value
        $t = $line.Trim()
        if ($t.StartsWith('#') -or $line -notmatch '(?i)\b(fastfetch|neofetch)\b') { return $line }
        if ($t -match '(?i)^(Set|New)-Alias\b') { return $line }
        $opens  = ([regex]::Matches($line, '[{(]')).Count
        $closes = ([regex]::Matches($line, '[})]')).Count
        if ($opens -eq $closes) { [void]$hits.Add($t); return "# [frostbite-off] $line" }
        [void]$manual.Add("$pp  ->  $t")
        return $line
    })

    if ($mainProfiles -contains $pp) { $text = $text.TrimEnd("`r", "`n") + "`r`n" + $block }
    if ($text -eq $orig) { continue }

    try {
        if (-not (Test-Path "$pp.before-frost")) { Copy-Item $pp "$pp.before-frost" }
        [System.IO.File]::WriteAllText($pp, $text, $latin1)
        Done "-> $pp"
        foreach ($h in $hits) { Done "   switched off: $h" }
    } catch {
        [void]$manual.Add("$pp  (needs admin to edit)")
    }
}
if ($manual.Count -gt 0) {
    Write-Host '    Could not switch these off safely - remove or comment them out by hand:' -ForegroundColor Yellow
    foreach ($m in $manual) { Write-Host "      $m" -ForegroundColor Yellow }
}

Write-Host ''
if (-not (Get-Command winfetch -ErrorAction SilentlyContinue)) {
    if (Ask 'winfetch is not installed. Install it from the PowerShell Gallery now?') {
        Install-Script winfetch -Scope CurrentUser
    } else { Done 'skipped - later: Install-Script winfetch' }
}

$hasCava = (Get-Command cava -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:ProgramFiles 'cava\cava.exe'))
if (-not $hasCava) {
    if (Ask 'cava is not installed. Install it with winget now?') {
        winget install --id karlstav.cava --exact
    } else { Done 'skipped - later: winget install --id karlstav.cava --exact' }
}

Write-Host ''
Write-Host '  All set.' -ForegroundColor White
Write-Host '  - Close every Windows Terminal window and open it again.'
Write-Host '  - Frost Clock and Frost Cava are in the dropdown next to the + tab button.'
Write-Host '  - GlazeWM users: see ..\glazewm\config.yaml (see the README).'
Write-Host ''
