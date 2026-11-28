param([int]$StartSpeedMs = 115)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$Host.UI.RawUI.WindowTitle = 'Frost Snake'

$ESC   = [char]27
$BLOCK = [string][char]0x2588
$DOT   = [char]0x00B7
$BULLET= [char]0x2022
$G_FLAKE = [char]0xF2DC
$G_GIFT  = [char]0xF06B
$BALL = [string][char]0xE0B6 + [char]0xE0B4
$H_LN  = [char]0x2500; $V_LN = [char]0x2502
$C_TL  = [char]0x256D; $C_TR = [char]0x256E; $C_BL = [char]0x2570; $C_BR = [char]0x256F

function Fg([int]$r, [int]$g, [int]$b) { return "$ESC[0;38;2;$r;$g;${b}m" }
$S_SNOWBALL = Fg 242 248 255
$S_BERRY    = Fg 214 64 84
$S_DEF   = "$ESC[0m"
$S_TEXT  = Fg 223 234 245
$S_MIST  = Fg 159 179 200
$S_ICE   = Fg 168 216 240
$S_DIM   = Fg 58 90 122
$S_FAR   = Fg 79 106 134
$S_HEAD  = Fg 200 236 255
$S_BOLD  = "$ESC[0;1;38;2;255;255;255m"
$BodyStyles = @(
    (Fg 214 236 250), (Fg 190 224 246), (Fg 168 216 240), (Fg 146 202 234),
    (Fg 127 184 224), (Fg 108 166 212), (Fg 92 148 198), (Fg 79 132 184)
)

$ScoreFile = Join-Path $env:USERPROFILE '.config\frostbite\snake-highscore.txt'
$Best = 0
try { if (Test-Path $ScoreFile) { $Best = [int](Get-Content $ScoreFile -Raw) } } catch { }

$Rng = New-Object System.Random

function New-Game {
    $script:BoardW = [Math]::Max(10, [int](([Console]::WindowWidth - 4) / 2))
    $script:BoardH = [Math]::Max(6, [Console]::WindowHeight - 4)
    $cx = [int]($script:BoardW / 2); $cy = [int]($script:BoardH / 2)
    $script:Snake = New-Object System.Collections.Generic.List[int[]]
    for ($i = 0; $i -lt 4; $i++) { $script:Snake.Add(@(($cx - $i), $cy)) }
    $script:Dir = @(1, 0)
    $script:Queue = New-Object System.Collections.Generic.Queue[int[]]
    $script:Score = 0
    $script:Speed = $StartSpeedMs
    $script:State = 'play'
    $script:Gift = $null
    $script:GiftTicks = 0
    $script:Food = New-FreeCell
    $script:SizeKey = "$([Console]::WindowWidth)x$([Console]::WindowHeight)"
    $script:Flakes = New-Object System.Collections.ArrayList
    $n = [Math]::Max(6, [int]([Console]::WindowWidth * [Console]::WindowHeight / 60))
    for ($i = 0; $i -lt $n; $i++) {
        [void]$script:Flakes.Add(@{ X = $Rng.NextDouble() * [Console]::WindowWidth; Y = $Rng.NextDouble() * [Console]::WindowHeight
                Speed = 0.08 + $Rng.NextDouble() * 0.2; Near = ($Rng.NextDouble() -lt 0.3) })
    }
    [Console]::Write("$ESC[2J")
}

function Test-OnSnake([int]$x, [int]$y) {
    foreach ($p in $script:Snake) { if ($p[0] -eq $x -and $p[1] -eq $y) { return $true } }
    return $false
}

function New-FreeCell {
    for ($try = 0; $try -lt 500; $try++) {
        $x = $Rng.Next(0, $script:BoardW); $y = $Rng.Next(0, $script:BoardH)
        if (-not (Test-OnSnake $x $y)) {
            if ($script:Food -and $script:Food[0] -eq $x -and $script:Food[1] -eq $y) { continue }
            return @($x, $y)
        }
    }
    return @(0, 0)
}

function Read-Input {
    while ([Console]::KeyAvailable) {
        $k = [Console]::ReadKey($true).Key
        $want = $null
        switch ($k) {
            'UpArrow'    { $want = @(0, -1) } 'W' { $want = @(0, -1) }
            'DownArrow'  { $want = @(0, 1) }  'S' { $want = @(0, 1) }
            'LeftArrow'  { $want = @(-1, 0) } 'A' { $want = @(-1, 0) }
            'RightArrow' { $want = @(1, 0) }  'D' { $want = @(1, 0) }
            'P'          { if ($script:State -eq 'play') { $script:State = 'paused' } elseif ($script:State -eq 'paused') { $script:State = 'play' } }
            'R'          { New-Game }
            'Spacebar'   { if ($script:State -eq 'over') { New-Game } }
            'Escape'     { $script:Quit = $true }
            'Q'          { $script:Quit = $true }
        }
        if ($want -and $script:State -eq 'play' -and $script:Queue.Count -lt 2) {
            $last = $script:Dir
            if ($script:Queue.Count -gt 0) { $last = $script:Queue.ToArray()[$script:Queue.Count - 1] }
            if (-not ($want[0] -eq -$last[0] -and $want[1] -eq -$last[1]) -and
                -not ($want[0] -eq $last[0] -and $want[1] -eq $last[1])) {
                $script:Queue.Enqueue($want)
            }
        }
    }
}

function Step-Game {
    if ($script:Queue.Count -gt 0) { $script:Dir = $script:Queue.Dequeue() }
    $head = $script:Snake[0]
    $nx = $head[0] + $script:Dir[0]; $ny = $head[1] + $script:Dir[1]

    $eating = ($nx -eq $script:Food[0] -and $ny -eq $script:Food[1])
    $gifting = ($script:Gift -and $nx -eq $script:Gift[0] -and $ny -eq $script:Gift[1])

    $hit = ($nx -lt 0 -or $ny -lt 0 -or $nx -ge $script:BoardW -or $ny -ge $script:BoardH)
    if (-not $hit) {
        $limit = $script:Snake.Count - 1
        if ($eating -or $gifting) { $limit = $script:Snake.Count }
        for ($i = 0; $i -lt $limit; $i++) {
            if ($script:Snake[$i][0] -eq $nx -and $script:Snake[$i][1] -eq $ny) { $hit = $true; break }
        }
    }
    if ($hit) {
        $script:State = 'over'
        if ($script:Score -gt $script:Best) {
            $script:Best = $script:Score
            try { Set-Content -Path $ScoreFile -Value $script:Best } catch { }
        }
        return
    }

    $script:Snake.Insert(0, @($nx, $ny))
    if ($eating) {
        $script:Score += 1
        $script:Speed = [Math]::Max(55, $script:Speed - 2)
        $script:Food = New-FreeCell
        if (-not $script:Gift -and $Rng.NextDouble() -lt 0.25) {
            $script:Gift = New-FreeCell
            $script:GiftTicks = 60
        }
    } elseif ($gifting) {
        $script:Score += 3
        $script:Gift = $null
    } else {
        $script:Snake.RemoveAt($script:Snake.Count - 1)
    }
    if ($script:Gift) {
        $script:GiftTicks--
        if ($script:GiftTicks -le 0) { $script:Gift = $null }
    }
}

function Draw-Frame {
    $w = [Console]::WindowWidth; $h = [Console]::WindowHeight
    $size = $w * $h
    $chars = (' ' * $size).ToCharArray()
    $style = New-Object 'string[]' $size
    for ($i = 0; $i -lt $size; $i++) { $style[$i] = $S_DEF }
    $put = {
        param([int]$x, [int]$y, [string]$text, [string]$st)
        if ($y -lt 0 -or $y -ge $h) { return }
        for ($k = 0; $k -lt $text.Length; $k++) {
            $xx = $x + $k
            if ($xx -lt 0 -or $xx -ge $w) { continue }
            $chars[$y * $w + $xx] = $text[$k]; $style[$y * $w + $xx] = $st
        }
    }

    foreach ($f in $script:Flakes) {
        $f.Y += $f.Speed; $f.X += [Math]::Sin($f.Y * 0.5) * 0.06
        if ($f.Y -ge $h) { $f.Y = 0; $f.X = $Rng.NextDouble() * $w }
        $fx = [int][Math]::Floor($f.X); $fy = [int][Math]::Floor($f.Y)
        if ($fx -ge 0 -and $fx -lt $w -and $fy -ge 0 -and $fy -lt $h) {
            if ($f.Near) { & $put $fx $fy ([string]$BULLET) $S_MIST } else { & $put $fx $fy ([string]$DOT) $S_FAR }
        }
    }

    & $put 2 0 "$G_FLAKE  frost snake" $S_ICE
    $right = "score $($script:Score)   best $($script:Best)"
    & $put ($w - $right.Length - 2) 0 $right $S_MIST

    $bx = 1; $by = 1; $bw = $script:BoardW * 2 + 2; $bh = $script:BoardH + 2
    & $put $bx $by ([string]$C_TL + ([string]$H_LN * ($bw - 2)) + [string]$C_TR) $S_DIM
    for ($y = 1; $y -lt $bh - 1; $y++) {
        & $put $bx ($by + $y) ([string]$V_LN) $S_DIM
        & $put ($bx + $bw - 1) ($by + $y) ([string]$V_LN) $S_DIM
    }
    & $put $bx ($by + $bh - 1) ([string]$C_BL + ([string]$H_LN * ($bw - 2)) + [string]$C_BR) $S_DIM

    $ox = $bx + 1; $oy = $by + 1
    & $put ($ox + $script:Food[0] * 2) ($oy + $script:Food[1]) $BALL $S_SNOWBALL
    if ($script:Gift -and -not ($script:GiftTicks -lt 15 -and ($script:GiftTicks % 2) -eq 0)) {
        & $put ($ox + $script:Gift[0] * 2) ($oy + $script:Gift[1]) $BALL $S_BERRY
    }
    for ($i = $script:Snake.Count - 1; $i -ge 0; $i--) {
        $p = $script:Snake[$i]
        if ($i -eq 0) { $st = $S_HEAD } else { $st = $BodyStyles[[Math]::Min($BodyStyles.Count - 1, [int](($i - 1) / 2))] }
        & $put ($ox + $p[0] * 2) ($oy + $p[1]) ($BLOCK + $BLOCK) $st
    }

    $hint = 'arrows move  -  p pause  -  r restart  -  esc quit'
    if ($hint.Length -lt $w - 4) { & $put 2 ($h - 1) $hint $S_DIM }
    if ($script:State -eq 'paused') {
        $m = '  paused - press p  '
        & $put ([int](($w - $m.Length) / 2)) ([int]($h / 2)) $m $S_BOLD
    } elseif ($script:State -eq 'over') {
        $m1 = '  frozen solid!  '
        $m2 = "  score $($script:Score)  -  best $($script:Best)  "
        $m3 = '  space or r to play again  '
        $cy = [int]($h / 2) - 1
        & $put ([int](($w - $m1.Length) / 2)) $cy $m1 $S_BOLD
        & $put ([int](($w - $m2.Length) / 2)) ($cy + 1) $m2 $S_ICE
        & $put ([int](($w - $m3.Length) / 2)) ($cy + 2) $m3 $S_MIST
    }

    $sb = New-Object System.Text.StringBuilder ($size * 6)
    for ($y = 0; $y -lt $h; $y++) {
        [void]$sb.Append("$ESC[$($y + 1);1H")
        $current = ''
        for ($x = 0; $x -lt ($w - 1); $x++) {
            $i = $y * $w + $x
            if ($style[$i] -ne $current) { [void]$sb.Append($style[$i]); $current = $style[$i] }
            [void]$sb.Append($chars[$i])
        }
    }
    [void]$sb.Append($S_DEF)
    [Console]::Write($sb.ToString())
}

[Console]::Write("$ESC[?25l")
$Quit = $false
$Food = $null
New-Game
$clock = [System.Diagnostics.Stopwatch]::StartNew()
$nextStep = 0
try {
    while (-not $script:Quit) {
        if ("$([Console]::WindowWidth)x$([Console]::WindowHeight)" -ne $script:SizeKey) { New-Game }
        Read-Input
        if ($script:State -eq 'play' -and $clock.ElapsedMilliseconds -ge $nextStep) {
            Step-Game
            $delay = $script:Speed
            if ($script:Dir[1] -ne 0) { $delay = [int]($delay * 1.35) }
            $nextStep = $clock.ElapsedMilliseconds + $delay
        }
        Draw-Frame
        Start-Sleep -Milliseconds 30
    }
} finally {
    [Console]::Write("$ESC[0m$ESC[?25h$ESC[2J$ESC[H")
}
