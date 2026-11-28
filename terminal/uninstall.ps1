$ErrorActionPreference = 'Stop'

function Done($text) { Write-Host "    $text" -ForegroundColor DarkGray }
function Ask($question) {
    $a = Read-Host "  $question [y/N]"
    return ($a -match '^(y|yes)$')
}

function Revert($target) {
    $backup = "$target.before-frost"
    if (Test-Path $backup) {
        Move-Item $backup $target -Force
        Done "restored your old $target"
    } elseif (Test-Path $target) {
        Remove-Item $target -Force
        Done "removed $target"
    }
}

Write-Host ''
Write-Host '  Removing Frostbite terminal desktop' -ForegroundColor White
Write-Host ''

$fragDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\Frostbite'
Revert (Join-Path $fragDir 'frostbite.json')
if ((Test-Path $fragDir) -and -not (Get-ChildItem $fragDir)) { Remove-Item $fragDir; Done "removed $fragDir" }

$frost = Join-Path $env:USERPROFILE '.config\frostbite'
Get-Process frost-glide -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 300
foreach ($f in 'frost-clock.ps1', 'frost-cava.ps1', 'frost-music.ps1', 'frost-snake.ps1', 'frost-glide.exe', 'launch-frost-desktop.ps1') { Revert (Join-Path $frost $f) }
if ((Test-Path $frost) -and -not (Get-ChildItem $frost)) { Remove-Item $frost; Done "removed $frost" }

$latin1 = [System.Text.Encoding]::GetEncoding(28591)
$docs = [Environment]::GetFolderPath('MyDocuments')
$allProfiles = @(
    (Join-Path $docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1')
    (Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1')
    (Join-Path $docs 'WindowsPowerShell\profile.ps1')
    (Join-Path $docs 'PowerShell\profile.ps1')
    (Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\profile.ps1')
    (Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\Microsoft.PowerShell_profile.ps1')
    (Join-Path $env:ProgramFiles 'PowerShell\7\profile.ps1')
    (Join-Path $env:ProgramFiles 'PowerShell\7\Microsoft.PowerShell_profile.ps1')
)
foreach ($pp in $allProfiles) {
    if (-not (Test-Path $pp)) { continue }
    $text = [System.IO.File]::ReadAllText($pp, $latin1)
    $new = [regex]::Replace($text, '(?s)\r?\n?# >>> frostbite >>>.*?# <<< frostbite <<<\r?\n?', "`r`n")
    $new = [regex]::Replace($new, '(?m)^# \[frostbite-off\] ', '')
    if ($new -ne $text) {
        try {
            [System.IO.File]::WriteAllText($pp, $new, $latin1)
            Done "cleaned $pp (original copy kept at $pp.before-frost)"
        } catch { Write-Host "    could not edit $pp - run as admin" -ForegroundColor Yellow }
    }
}

Revert (Join-Path $env:USERPROFILE '.config\winfetch\config.ps1')
Revert (Join-Path $env:USERPROFILE '.config\cava\config')

Write-Host ''
if (Get-Command winfetch -ErrorAction SilentlyContinue) {
    if (Ask 'Also uninstall winfetch?') { Uninstall-Script winfetch }
}
if (Get-Command winget -ErrorAction SilentlyContinue) {
    if (Ask 'Also uninstall cava?') { winget uninstall --id karlstav.cava --exact }
}

Write-Host ''
Write-Host '  Done. Restart Windows Terminal to drop the Frost profiles.' -ForegroundColor White
Write-Host '  If you merged the GlazeWM settings, remove the launch-frost-desktop line'
Write-Host '  from startup_commands in your GlazeWM config (and undo the gaps/colours if you like).'
Write-Host ''
