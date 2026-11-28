$Host.UI.RawUI.WindowTitle = 'Frost Cava'

$candidates = @()
$cmd = Get-Command cava -ErrorAction SilentlyContinue
if ($cmd) { $candidates += $cmd.Source }
$candidates += @(
    (Join-Path $env:ProgramFiles 'cava\cava.exe')
    (Join-Path ${env:ProgramFiles(x86)} 'cava\cava.exe')
    (Join-Path $env:LOCALAPPDATA 'Programs\cava\cava.exe')
    (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\cava.exe')
)

$cava = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $cava) {
    Write-Host ''
    Write-Host '  cava is not installed yet.' -ForegroundColor Cyan
    Write-Host '  Install it with:  winget install --id karlstav.cava --exact'
    Write-Host '  then open this window again.'
    Write-Host ''
    Read-Host '  Press Enter to close'
    exit 1
}

$config = Join-Path $env:USERPROFILE '.config\cava\config'
if (Test-Path $config) { & $cava -p $config } else { & $cava }
