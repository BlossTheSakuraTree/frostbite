$FrostPixels = @(
    "............B............"
    "............B............"
    "..........B.B.B.........."
    "...........BBB..........."
    "............B............"
    "....B....BI.I.IB....B...."
    "..B.B..B...III...B..B.B.."
    "...BB..I....I....I..BB..."
    "...BBBII....I....IIBBB..."
    "..BB..II....I....II..BB.."
    ".....II.II..W..II.II....."
    "....BB....WWWWW....BB...."
    "...........WWW..........."
    "....BB....WWWWW....BB...."
    ".....II.II..W..II.II....."
    "..BB..II....I....II..BB.."
    "...BBBII....I....IIBBB..."
    "...BB..I....I....I..BB..."
    "..B.B..B...III...B..B.B.."
    "....B....BI.I.IB....B...."
    "............B............"
    "...........BBB..........."
    "..........B.B.B.........."
    "............B............"
    "............B............"
    "........................."
)
$FrostColors = @{
    'W' = '242;248;255'
    'I' = '168;216;240'
    'B' = '127;184;224'
}

$frostEsc   = [char]27
$frostUpper = [string][char]0x2580
$frostLower = [string][char]0x2584
$CustomAscii = @()
for ($row = 0; $row -lt $FrostPixels.Count; $row += 2) {
    $top = $FrostPixels[$row]
    $bot = $FrostPixels[$row + 1]
    $line = ''
    for ($x = 0; $x -lt $top.Length; $x++) {
        $t = [string]$top[$x]
        $b = [string]$bot[$x]
        $tc = $FrostColors[$t]
        $bc = $FrostColors[$b]
        if ($tc -and $bc) {
            $line += "$frostEsc[38;2;${tc}m$frostEsc[48;2;${bc}m$frostUpper$frostEsc[0m"
        } elseif ($tc) {
            $line += "$frostEsc[38;2;${tc}m$frostUpper$frostEsc[0m"
        } elseif ($bc) {
            $line += "$frostEsc[38;2;${bc}m$frostLower$frostEsc[0m"
        } else {
            $line += ' '
        }
    }
    $CustomAscii += $line
}
$imgwidth = $FrostPixels[0].Length

$ShowPkgs    = @("winget", "scoop")
$memorystyle = 'bartext'
$diskstyle   = 'bartext'
$ShowDisks   = @("C:")

function info_custom_winter {
    $today = (Get-Date).Date
    $y = $today.Year
    $solstice = Get-Date -Year $y -Month 12 -Day 21 -Hour 0 -Minute 0 -Second 0
    $solstice = $solstice.Date
    if ($today.Month -le 3) {
        $spring = (Get-Date -Year $y -Month 3 -Day 20).Date
    } else {
        $spring = (Get-Date -Year ($y + 1) -Month 3 -Day 20).Date
    }

    if ($today -eq $solstice) {
        $text = "longest night of the year - tonight"
    } elseif ($today -lt $solstice -and $today.Month -ge 9) {
        $text = "$(($solstice - $today).Days) nights until the solstice"
    } elseif ($today -lt $spring) {
        $text = "$(($spring - $today).Days) days until spring"
    } else {
        $text = "$(($solstice - $today).Days) days until winter returns"
    }
    return @{ title = "Winter"; content = $text }
}

@(
    "title"
    "dashes"
    "os"
    "computer"
    "kernel"
    "uptime"
    "pwsh"
    "terminal"
    "cpu"
    "gpu"
    "memory"
    "disk"
    "custom_winter"
    "blank"
    "colorbar"
)
