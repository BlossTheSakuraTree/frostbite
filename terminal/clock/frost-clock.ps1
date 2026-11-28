param(
    [switch]$NoSeconds,
    [switch]$Mini,
    [int]$FrameMs = 120
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

$ESC    = [char]27
$BLOCK  = [char]0x2588
$LOWER  = [char]0x2584
$DOT    = [char]0x00B7
$BULLET = [char]0x2022

$Font = @{
    '0' = @('.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.')
    '1' = @('..#..', '.##..', '..#..', '..#..', '..#..', '..#..', '.###.')
    '2' = @('.###.', '#...#', '....#', '..##.', '.#...', '#....', '#####')
    '3' = @('####.', '....#', '....#', '.###.', '....#', '....#', '####.')
    '4' = @('#...#', '#...#', '#...#', '#####', '....#', '....#', '....#')
    '5' = @('#####', '#....', '#....', '####.', '....#', '....#', '####.')
    '6' = @('.###.', '#....', '#....', '####.', '#...#', '#...#', '.###.')
    '7' = @('#####', '....#', '...#.', '..#..', '..#..', '..#..', '..#..')
    '8' = @('.###.', '#...#', '#...#', '.###.', '#...#', '#...#', '.###.')
    '9' = @('.###.', '#...#', '#...#', '.####', '....#', '....#', '.###.')
    ':' = @('.', '#', '.', '.', '.', '#', '.')
}

function Fg([int]$r, [int]$g, [int]$b) { return "$ESC[38;2;$r;$g;${b}m" }
$Pal = @(
    "$ESC[0m"
    (Fg 255 255 255)
    (Fg 168 214 242)
    (Fg 154 204 238)
    (Fg 140 194 234)
    (Fg 126 184 230)
    (Fg 112 172 224)
    (Fg 99 160 217)
    (Fg 87 148 210)
    (Fg 79 106 134)
    (Fg 159 179 200)
    (Fg 168 216 240)
)

$Rng = New-Object System.Random
$Flakes = New-Object System.Collections.ArrayList
function New-Flake([int]$w, [int]$h, [bool]$anywhere) {
    $near = ($Rng.NextDouble() -lt 0.35)
    if ($anywhere) { $y = $Rng.NextDouble() * $h } else { $y = -1.0 }
    $f = @{
        X     = $Rng.NextDouble() * $w
        Y     = $y
        Speed = 0.10 + $Rng.NextDouble() * 0.25
        Drift = ($Rng.NextDouble() - 0.5) * 0.12
        Near  = $near
    }
    if ($near) { $f.Speed += 0.12 }
    return $f
}

function Draw-Frame {
    $w = [Console]::WindowWidth
    $h = [Console]::WindowHeight
    if ($w -lt 10 -or $h -lt 5) { return }

    $size = $w * $h
    if ($script:LastSize -ne "$w x $h") {
        $script:LastSize = "$w x $h"
        [Console]::Write("$ESC[2J")
        $Flakes.Clear()
        $density = 55
        if ($Mini) { $density = 90 }
        $count = [Math]::Max(4, [int]($size / $density))
        for ($i = 0; $i -lt $count; $i++) { [void]$Flakes.Add((New-Flake $w $h $true)) }
    }

    $chars = (' ' * $size).ToCharArray()
    $cols  = New-Object 'int[]' $size

    foreach ($f in $Flakes) {
        $f.Y += $f.Speed
        $f.X += $f.Drift + [Math]::Sin($f.Y * 0.6) * 0.05
        if ($f.Y -ge $h) {
            $n = New-Flake $w $h $false
            $f.X = $n.X; $f.Y = $n.Y; $f.Speed = $n.Speed; $f.Drift = $n.Drift; $f.Near = $n.Near
        }
        if ($f.X -lt 0) { $f.X += $w }
        if ($f.X -ge $w) { $f.X -= $w }
        $fx = [int][Math]::Floor($f.X); $fy = [int][Math]::Floor($f.Y)
        if ($fx -ge 0 -and $fx -lt $w -and $fy -ge 0 -and $fy -lt $h) {
            $idx = $fy * $w + $fx
            if ($f.Near) { $chars[$idx] = $BULLET; $cols[$idx] = 10 }
            else         { $chars[$idx] = $DOT;    $cols[$idx] = 9 }
        }
    }

    $now = Get-Date
    $text = $now.ToString('HH:mm:ss')
    $px = 2
    if ($Mini) { $px = 1 }
    $widthOf = {
        param($t, $p)
        $total = 0
        foreach ($c in $t.ToCharArray()) { $total += ($Font[[string]$c][0].Length + 1) * $p }
        return $total - $p
    }
    if ($NoSeconds -or (& $widthOf $text $px) -gt ($w - 4)) { $text = $now.ToString('HH:mm') }
    if ((& $widthOf $text $px) -gt ($w - 4)) { $px = 1 }
    $textW = & $widthOf $text $px
    $glyphH = 7
    $blockH = $glyphH + 3
    $x0 = [int][Math]::Max(0, ($w - $textW) / 2)
    $y0 = [int][Math]::Max(1, ($h - $blockH) / 2) + 1

    $cx = $x0
    foreach ($c in $text.ToCharArray()) {
        $g = $Font[[string]$c]
        $gw = $g[0].Length
        for ($row = 0; $row -lt $glyphH; $row++) {
            for ($col = 0; $col -lt $gw; $col++) {
                if ($g[$row][$col] -ne '#') { continue }
                $above = ($row -eq 0) -or ($g[$row - 1][$col] -ne '#')
                for ($k = 0; $k -lt $px; $k++) {
                    $sx = $cx + $col * $px + $k
                    $sy = $y0 + $row
                    if ($sx -ge $w -or $sy -ge $h) { continue }
                    $idx = $sy * $w + $sx
                    $chars[$idx] = $BLOCK
                    $cols[$idx] = 2 + $row
                    if ($above -and $sy -ge 1) {
                        $cap = ($sy - 1) * $w + $sx
                        $chars[$cap] = $LOWER
                        $cols[$cap] = 1
                    }
                }
            }
        }
        $cx += ($gw + 1) * $px
    }

    if ($Mini) {
        $date = ($now.ToString('ddd') + ' ' + $DOT + ' ' + $now.ToString('d MMM')).ToLower()
    } else {
        $date = ($now.ToString('dddd') + '  ' + $DOT + '  ' + $now.ToString('d MMMM yyyy')).ToLower()
    }
    $dy = $y0 + $glyphH + 2
    if ($dy -lt $h) {
        $dx = [int][Math]::Max(0, ($w - $date.Length) / 2)
        for ($i = 0; $i -lt $date.Length -and ($dx + $i) -lt $w; $i++) {
            $idx = $dy * $w + $dx + $i
            $chars[$idx] = $date[$i]
            if ($date[$i] -eq $DOT) { $cols[$idx] = 11 } else { $cols[$idx] = 10 }
        }
    }

    $sb = New-Object System.Text.StringBuilder ($size * 4)
    for ($y = 0; $y -lt $h; $y++) {
        [void]$sb.Append("$ESC[$($y + 1);1H")
        $current = -1
        $rowStart = $y * $w
        for ($x = 0; $x -lt ($w - 1); $x++) {
            $idx = $rowStart + $x
            $ci = $cols[$idx]
            if ($ci -ne $current) { [void]$sb.Append($Pal[$ci]); $current = $ci }
            [void]$sb.Append($chars[$idx])
        }
    }
    [void]$sb.Append("$ESC[0m")
    [Console]::Write($sb.ToString())
}

$script:LastSize = ''
if ($Mini) { $Host.UI.RawUI.WindowTitle = 'Frost Mini Clock' } else { $Host.UI.RawUI.WindowTitle = 'Frost Clock' }
[Console]::Write("$ESC[?25l$ESC[2J")
$quit = $false
try {
    while (-not $quit) {
        while ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true).Key
            if ($k -eq 'Escape' -or $k -eq 'Q') { $quit = $true }
        }
        if ($quit) { break }
        Draw-Frame
        Start-Sleep -Milliseconds $FrameMs
    }
} finally {
    [Console]::Write("$ESC[0m$ESC[?25h$ESC[2J$ESC[H")
}
