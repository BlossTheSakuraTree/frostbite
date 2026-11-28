param(
    [int]$FrameMs = 150,
    [int]$CoverPx = 22,
    [switch]$NoSixel
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$Host.UI.RawUI.WindowTitle = 'Frost Music'

$ESC = [char]27
$UPPER  = [char]0x2580
$HEAVY  = [char]0x2501
$LIGHT  = [char]0x2500
$KNOB   = [char]0x25CF
$DOT    = [char]0x00B7
$BULLET = [char]0x2022
$PLAY   = [char]0xF04B
$PAUSE  = [char]0xF04C
$NOTE   = [char]0xF001
$PREV   = [char]0xF048
$CAP_L  = [char]0xE0B6
$CAP_R  = [char]0xE0B4
$NEXT   = [char]0xF051

function Fg([int]$r, [int]$g, [int]$b) { return "$ESC[0;38;2;$r;$g;${b}m" }
$S_DEF    = "$ESC[0m"
$S_TITLE  = "$ESC[0;1;38;2;255;255;255m"
$S_ARTIST = Fg 159 179 200
$S_ACCENT = Fg 168 216 240
$S_DIM    = Fg 58 90 122
$S_FAR    = Fg 79 106 134
$S_NEAR   = Fg 159 179 200
$S_KNOB   = Fg 255 255 255

$MediaOk = $false
try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    Add-Type -AssemblyName System.Drawing
    $script:AsTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
            $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
            $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
    function Await($op, [Type]$resultType) {
        $task = $script:AsTaskGeneric.MakeGenericMethod($resultType).Invoke($null, @($op))
        [void]$task.Wait(3000)
        return $task.Result
    }
    $null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
    $null = [Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]
    $null = [Windows.Storage.Streams.IInputStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
    $Manager = Await ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) `
                     ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])
    $MediaOk = $true
} catch {
    $MediaError = $_.Exception.Message
}

$SixelOk = $false
if (-not $NoSixel) {
    try {
        Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Text;
public static class FrostSixel {
    // Adaptive palette: the 255 most common colours of this cover (4-bit bins,
    // averaged), each pixel mapped to its nearest palette colour. No dithering,
    // so album art stays smooth. Returns a complete DCS sixel string.
    public static string Encode(Bitmap bmp) {
        int w = bmp.Width, h = bmp.Height;
        int[] rgb = new int[w * h];
        long[] sr = new long[4096], sg = new long[4096], sbl = new long[4096];
        int[] cnt = new int[4096];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                Color c = bmp.GetPixel(x, y);
                int v = (c.R << 16) | (c.G << 8) | c.B;
                rgb[y * w + x] = v;
                int k = ((c.R >> 4) << 8) | ((c.G >> 4) << 4) | (c.B >> 4);
                sr[k] += c.R; sg[k] += c.G; sbl[k] += c.B; cnt[k]++;
            }
        }
        int[] order = new int[4096];
        for (int i = 0; i < 4096; i++) order[i] = i;
        int[] keys = new int[4096];
        for (int i = 0; i < 4096; i++) keys[i] = -cnt[i];
        Array.Sort(keys, order);
        int n = 0;
        int[] pr = new int[255], pg = new int[255], pb = new int[255];
        for (int i = 0; i < 4096 && n < 255; i++) {
            int k = order[i];
            if (cnt[k] == 0) break;
            pr[n] = (int)(sr[k] / cnt[k]); pg[n] = (int)(sg[k] / cnt[k]); pb[n] = (int)(sbl[k] / cnt[k]);
            n++;
        }
        if (n == 0) { n = 1; }
        byte[] idx = new byte[w * h];
        System.Collections.Generic.Dictionary<int, byte> cache = new System.Collections.Generic.Dictionary<int, byte>();
        for (int i = 0; i < w * h; i++) {
            int v = rgb[i];
            byte best;
            if (!cache.TryGetValue(v, out best)) {
                int r = (v >> 16) & 255, g = (v >> 8) & 255, b = v & 255;
                int bd = int.MaxValue;
                for (int j = 0; j < n; j++) {
                    int dr = pr[j] - r, dg = pg[j] - g, db = pb[j] - b;
                    int d = dr * dr + dg * dg + db * db;
                    if (d < bd) { bd = d; best = (byte)j; }
                }
                cache[v] = best;
            }
            idx[i] = best;
        }
        StringBuilder sb = new StringBuilder(w * h);
        sb.Append("\u001bP0;1;0q\"1;1;").Append(w).Append(';').Append(h);
        for (int j = 0; j < n; j++) {
            sb.Append('#').Append(j).Append(";2;").Append(pr[j] * 100 / 255).Append(';')
              .Append(pg[j] * 100 / 255).Append(';').Append(pb[j] * 100 / 255);
        }
        bool[] inBand = new bool[256];
        for (int y0 = 0; y0 < h; y0 += 6) {
            Array.Clear(inBand, 0, 256);
            for (int y = y0; y < y0 + 6 && y < h; y++)
                for (int x = 0; x < w; x++) inBand[idx[y * w + x]] = true;
            bool first = true;
            for (int c = 0; c < n; c++) {
                if (!inBand[c]) continue;
                if (!first) sb.Append((char)36);
                first = false;
                sb.Append('#').Append(c);
                char prev = '\0'; int run = 0;
                for (int x = 0; x <= w; x++) {
                    char ch = '\0';
                    if (x < w) {
                        int bits = 0;
                        for (int k = 0; k < 6; k++) {
                            int y = y0 + k;
                            if (y < h && idx[y * w + x] == c) bits |= 1 << k;
                        }
                        ch = (char)(63 + bits);
                    }
                    if (ch == prev && x < w) { run++; continue; }
                    if (run > 0) {
                        if (run > 3) sb.Append('!').Append(run).Append(prev);
                        else sb.Append(prev, run);
                    }
                    prev = ch; run = 1;
                }
            }
            sb.Append('-');
        }
        sb.Append("\u001b\\");
        return sb.ToString();
    }
}
"@
        $SixelOk = $true
    } catch { $SixelOk = $false }
}

$Now = @{ Title = ''; Artist = ''; App = ''; Playing = $false; Pos = 0.0; Len = 0.0; Stamp = [DateTime]::UtcNow; Cover = $null; Sixel = $null }
$SixelDirty = $true
$PrevRows = $null
$LastCoverKey = ''
$CoverTries = 0
$Session = $null
$CoverError = ''
$CoverFirstError = ''

function Read-ThumbnailBytes($props) {
    $ras = Await ($props.Thumbnail.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType])
    $toStream = [System.IO.WindowsRuntimeStreamExtensions].GetMethod(
        'AsStreamForRead', [Type[]]@([Windows.Storage.Streams.IInputStream]))
    $net = $toStream.Invoke($null, @($ras))
    $ms = New-Object System.IO.MemoryStream
    $net.CopyTo($ms)
    $net.Dispose()
    return , $ms.ToArray()
}

function Get-Cover($props) {
    try {
        if (-not $props.Thumbnail) { $script:CoverError = 'player sent no cover'; return $null }
        $script:CoverError = 'reading cover...'
        $bytes = Read-ThumbnailBytes $props
        if (-not $bytes -or $bytes.Length -eq 0) { $script:CoverError = 'cover was empty'; return $null }
        $script:CoverError = 'decoding cover...'
        $ms = New-Object System.IO.MemoryStream(, $bytes)
        $img = [System.Drawing.Image]::FromStream($ms)
        $n = $CoverPx
        $small = New-Object System.Drawing.Bitmap($n, $n)
        $g = [System.Drawing.Graphics]::FromImage($small)
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $g.DrawImage($img, 0, 0, $n, $n)
        $g.Dispose()
        $px = New-Object 'object[,]' $n, $n
        for ($y = 0; $y -lt $n; $y++) {
            for ($x = 0; $x -lt $n; $x++) {
                $c = $small.GetPixel($x, $y)
                $px[$y, $x] = @($c.R, $c.G, $c.B)
            }
        }
        $small.Dispose()
        $Now.Sixel = $null
        if ($SixelOk) {
            try {
                $sw = $n * 10; $sh = [int]($n / 2) * 20
                $big = New-Object System.Drawing.Bitmap($sw, $sh)
                $g2 = [System.Drawing.Graphics]::FromImage($big)
                $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $g2.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $g2.DrawImage($img, 0, 0, $sw, $sh)
                $g2.Dispose()
                $Now.Sixel = [FrostSixel]::Encode($big)
                $big.Dispose()
            } catch { $Now.Sixel = $null }
        }
        $script:SixelDirty = $true
        $img.Dispose(); $ms.Dispose()
        $script:CoverError = ''
        return , $px
    } catch { $script:CoverError = $_.Exception.Message; return $null }
}

function Update-Media {
    if (-not $MediaOk) { return }
    try {
        $session = $Manager.GetCurrentSession()
        if (-not $session) { $Now.Title = ''; $script:Session = $null; return }
        $props = Await ($session.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])
        $info = $session.GetPlaybackInfo()
        $tl = $session.GetTimelineProperties()

        $Now.Title = [string]$props.Title
        $Now.Artist = [string]$props.Artist
        $Now.App = ([string]$session.SourceAppUserModelId -replace '\.exe$', '' -replace '^.*[!\\]', '').ToLower()
        $Now.Playing = ([string]$info.PlaybackStatus -eq 'Playing')
        $Now.Len = ($tl.EndTime - $tl.StartTime).TotalSeconds
        $Now.Pos = $tl.Position.TotalSeconds
        $Now.Stamp = $tl.LastUpdatedTime.UtcDateTime

        $key = "$($Now.Title)|$($Now.Artist)"
        if ($key -ne $script:LastCoverKey) {
            $script:LastCoverKey = $key
            $Now.Cover = $null
            $Now.Sixel = $null
            $script:SixelDirty = $true
            $script:CoverTries = 0
        }
        if (-not $Now.Cover -and $script:CoverTries -lt 10) {
            $script:CoverTries++
            $Now.Cover = Get-Cover $props
        }
        $script:Session = $session
    } catch { }
}

function Format-Time([double]$s) {
    if ($s -lt 0) { $s = 0 }
    $t = [TimeSpan]::FromSeconds([Math]::Floor($s))
    if ($t.Hours -gt 0) { return $t.ToString('h\:mm\:ss') }
    return $t.ToString('m\:ss')
}

function Fit([string]$text, [int]$max) {
    if ($max -le 1) { return '' }
    if ($text.Length -le $max) { return $text }
    return $text.Substring(0, $max - 1) + [char]0x2026
}

function Invoke-Media([string]$what) {
    if (-not $script:Session) { return }
    try {
        switch ($what) {
            'toggle' { $op = $script:Session.TryTogglePlayPauseAsync() }
            'next'   { $op = $script:Session.TrySkipNextAsync() }
            'prev'   { $op = $script:Session.TrySkipPreviousAsync() }
        }
        [void](Await $op ([bool]))
        $script:ForceQuery = $true
    } catch { }
}

$InputOk = $false
try {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class FrostInput {
    [StructLayout(LayoutKind.Explicit)]
    public struct INPUT_RECORD {
        [FieldOffset(0)]  public ushort EventType;
        [FieldOffset(4)]  public int    KeyDown;
        [FieldOffset(10)] public ushort VirtualKey;
        [FieldOffset(4)]  public short  MouseX;
        [FieldOffset(6)]  public short  MouseY;
        [FieldOffset(8)]  public uint   ButtonState;
        [FieldOffset(16)] public uint   EventFlags;
    }
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint m);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint m);
    [DllImport("kernel32.dll")] static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint n);
    [DllImport("kernel32.dll", EntryPoint = "ReadConsoleInputW")]
    static extern bool ReadConsoleInput(IntPtr h, [Out] INPUT_RECORD[] buf, uint len, out uint read);
    static uint lastButtons = 0;
    public static bool Enable() {
        IntPtr h = GetStdHandle(-10);
        uint m;
        if (!GetConsoleMode(h, out m)) return false;
        // + mouse input + extended flags, - quick edit (which would swallow clicks)
        m = (m | 0x0010 | 0x0080) & ~(uint)0x0040;
        return SetConsoleMode(h, m);
    }
    // Returns events as "click:x,y" or "key:<virtual key code>".
    public static string[] Poll() {
        IntPtr h = GetStdHandle(-10);
        uint n;
        if (!GetNumberOfConsoleInputEvents(h, out n) || n == 0) return new string[0];
        INPUT_RECORD[] buf = new INPUT_RECORD[n];
        uint read;
        if (!ReadConsoleInput(h, buf, n, out read)) return new string[0];
        System.Collections.Generic.List<string> outp = new System.Collections.Generic.List<string>();
        for (int i = 0; i < read; i++) {
            if (buf[i].EventType == 1 && buf[i].KeyDown != 0) {
                outp.Add("key:" + buf[i].VirtualKey);
            } else if (buf[i].EventType == 2 && buf[i].EventFlags == 0) {
                uint b = buf[i].ButtonState & 1;
                if (b == 1 && lastButtons == 0) outp.Add("click:" + buf[i].MouseX + "," + buf[i].MouseY);
                lastButtons = b;
            }
        }
        return outp.ToArray();
    }
}
"@
    $InputOk = [FrostInput]::Enable()
} catch { $InputOk = $false }

$Buttons = @()

function Read-Controls {
    $events = @()
    if ($InputOk) {
        try { $events = [FrostInput]::Poll() } catch { }
    } else {
        while ([Console]::KeyAvailable) { $events += "key:" + [int][Console]::ReadKey($true).Key }
    }
    foreach ($e in $events) {
        if ($e -like 'key:*') {
            switch ([int]$e.Substring(4)) {
                32 { Invoke-Media 'toggle' }
                37 { Invoke-Media 'prev' }
                39 { Invoke-Media 'next' }
                75 { Invoke-Media 'toggle' }
                74 { Invoke-Media 'prev' }
                76 { Invoke-Media 'next' }
                27 { $script:Quit = $true }
                81 { $script:Quit = $true }
            }
        } elseif ($e -like 'click:*') {
            $xy = $e.Substring(6).Split(',')
            $cx = [int]$xy[0]; $cy = [int]$xy[1]
            foreach ($b in $script:Buttons) {
                if ($cy -eq $b.Y -and $cx -ge $b.X1 -and $cx -le $b.X2) { Invoke-Media $b.Action }
            }
        }
    }
}

$Rng = New-Object System.Random
$Flakes = New-Object System.Collections.ArrayList
function Reset-Flakes([int]$w, [int]$h) {
    $Flakes.Clear()
    $n = [Math]::Max(4, [int]($w * $h / 45))
    for ($i = 0; $i -lt $n; $i++) {
        [void]$Flakes.Add(@{
                X = $Rng.NextDouble() * $w; Y = $Rng.NextDouble() * $h
                Speed = 0.06 + $Rng.NextDouble() * 0.16; Near = ($Rng.NextDouble() -lt 0.3)
            })
    }
}

function Draw-Frame {
    $w = [Console]::WindowWidth
    $h = [Console]::WindowHeight
    if ($w -lt 20 -or $h -lt 4) { return }
    $size = $w * $h
    if ($script:LastSize -ne "$w x $h") {
        $script:LastSize = "$w x $h"
        [Console]::Write("$ESC[2J")
        Reset-Flakes $w $h
        $script:SixelDirty = $true
        $script:PrevRows = $null
    }

    $script:CoverTop = -1
    $chars = (' ' * $size).ToCharArray()
    $style = New-Object 'string[]' $size
    for ($i = 0; $i -lt $size; $i++) { $style[$i] = $S_DEF }

    $put = {
        param([int]$x, [int]$y, [string]$text, [string]$st)
        if ($y -lt 0 -or $y -ge $h) { return }
        for ($k = 0; $k -lt $text.Length; $k++) {
            $xx = $x + $k
            if ($xx -lt 0 -or $xx -ge $w) { continue }
            $chars[$y * $w + $xx] = $text[$k]
            $style[$y * $w + $xx] = $st
        }
    }

    foreach ($f in $Flakes) {
        $f.Y += $f.Speed
        $f.X += [Math]::Sin($f.Y * 0.7) * 0.04
        if ($f.Y -ge $h) { $f.Y = 0; $f.X = $Rng.NextDouble() * $w }
        $fx = [int][Math]::Floor($f.X); $fy = [int][Math]::Floor($f.Y)
        $inCoverRows = ($Now.Sixel -and $fy -ge 1 -and $fy -le ([int]($CoverPx / 2)))
        if ($fx -ge 0 -and $fx -lt $w -and $fy -ge 0 -and $fy -lt $h -and -not $inCoverRows) {
            if ($f.Near) { & $put $fx $fy ([string]$BULLET) $S_NEAR } else { & $put $fx $fy ([string]$DOT) $S_FAR }
        }
    }

    if (-not $MediaOk) {
        & $put 2 1 'media info is not available here' $S_ARTIST
        & $put 2 2 'run this with powershell.exe (5.1)' $S_DIM
    } elseif (-not $Now.Title) {
        $msg = "$NOTE  nothing playing"
        & $put ([int](($w - $msg.Length) / 2)) ([int]($h / 2)) $msg $S_ARTIST
    } else {
        $top = 1
        $textX = 2
        $cw = $CoverPx; $ch = [int]($CoverPx / 2)
        if ($h -ge ($ch + 4) -and $w -ge ($cw + 24)) {
            $textX = $cw + 4
            $script:CoverTop = $top
            for ($row = 0; $row -lt $ch; $row++) {
                for ($col = 0; $col -lt $cw; $col++) {
                    $idx = ($top + $row) * $w + 2 + $col
                    if ($Now.Sixel) {
                        $style[$idx] = $null
                    } elseif ($Now.Cover) {
                        $a = $Now.Cover[($row * 2), $col]; $b = $Now.Cover[($row * 2 + 1), $col]
                        $chars[$idx] = $UPPER
                        $style[$idx] = "$ESC[0;38;2;$($a[0]);$($a[1]);$($a[2]);48;2;$($b[0]);$($b[1]);$($b[2])m"
                    } else {
                        $chars[$idx] = ' '
                        $style[$idx] = "$ESC[0;48;2;30;45;68m"
                    }
                }
            }
            if (-not $Now.Cover) {
                $boxStyle = "$ESC[0;38;2;159;179;200;48;2;30;45;68m"
                if ($script:CoverError) {
                    $msg = $script:CoverError
                    for ($row = 0; $row -lt $ch -and ($row * $cw) -lt $msg.Length; $row++) {
                        $part = $msg.Substring($row * $cw, [Math]::Min($cw, $msg.Length - $row * $cw))
                        & $put 2 ($top + $row) $part $boxStyle
                    }
                } else {
                    & $put 7 ($top + 2) ([string]$NOTE) "$ESC[0;38;2;168;216;240;48;2;30;45;68m"
                }
            }
        }

        $room = $w - $textX - 2
        & $put $textX $top (Fit $Now.Title $room) $S_TITLE
        & $put $textX ($top + 1) (Fit $Now.Artist $room) $S_ARTIST
        if ($Now.App) { & $put $textX ($top + 2) (Fit $Now.App $room) $S_DIM }

        $btnY = $top + [Math]::Max(4, $ch - 3)
        if ($Now.Playing) { $mid = $PAUSE } else { $mid = $PLAY }
        $pillBg   = "$ESC[0;38;2;223;234;245;48;2;30;45;68m"
        $pillCap  = "$ESC[0;38;2;30;45;68m"
        $playBg   = "$ESC[0;1;38;2;11;19;32;48;2;168;216;240m"
        $playCap  = "$ESC[0;38;2;168;216;240m"
        $bx = $textX
        & $put $bx $btnY ([string]$CAP_L) $pillCap
        & $put ($bx + 1) $btnY (' ' + $PREV + ' ') $pillBg
        & $put ($bx + 4) $btnY ([string]$CAP_R) $pillCap
        $px2 = $bx + 6
        & $put $px2 $btnY ([string]$CAP_L) $playCap
        & $put ($px2 + 1) $btnY ('  ' + $mid + '  ') $playBg
        & $put ($px2 + 6) $btnY ([string]$CAP_R) $playCap
        $nx2 = $px2 + 8
        & $put $nx2 $btnY ([string]$CAP_L) $pillCap
        & $put ($nx2 + 1) $btnY (' ' + $NEXT + ' ') $pillBg
        & $put ($nx2 + 4) $btnY ([string]$CAP_R) $pillCap
        $script:Buttons = @(
            @{ X1 = $bx;  X2 = $bx + 4;  Y = $btnY; Action = 'prev' }
            @{ X1 = $px2; X2 = $px2 + 6; Y = $btnY; Action = 'toggle' }
            @{ X1 = $nx2; X2 = $nx2 + 4; Y = $btnY; Action = 'next' }
        )

        $pos = $Now.Pos
        if ($Now.Playing) { $pos += ([DateTime]::UtcNow - $Now.Stamp).TotalSeconds }
        if ($Now.Len -gt 0 -and $pos -gt $Now.Len) { $pos = $Now.Len }

        $barY = [Math]::Min($h - 2, $top + $ch + 1)
        if ($h -lt ($ch + 4)) { $barY = $h - 2 }
        $barX = 2; $barW = $w - 4
        $filled = 0
        if ($Now.Len -gt 0) { $filled = [int][Math]::Round(($pos / $Now.Len) * ($barW - 1)) }
        for ($i = 0; $i -lt $barW; $i++) {
            if ($i -lt $filled) { & $put ($barX + $i) $barY ([string]$HEAVY) $S_ACCENT }
            elseif ($i -eq $filled) { & $put ($barX + $i) $barY ([string]$KNOB) $S_KNOB }
            else { & $put ($barX + $i) $barY ([string]$LIGHT) $S_DIM }
        }
        if ($barY + 1 -lt $h) {
            $tl = Format-Time $pos
            $tr = Format-Time $Now.Len
            & $put $barX ($barY + 1) $tl $S_ARTIST
            & $put ($barX + $barW - $tr.Length) ($barY + 1) $tr $S_ARTIST
        }
    }

    if (-not $script:PrevRows -or $script:PrevRows.Count -ne $h) { $script:PrevRows = New-Object 'string[]' $h }
    $coverFrom = $script:CoverTop
    $coverTo = $script:CoverTop + [int]($CoverPx / 2) - 1
    $sb = New-Object System.Text.StringBuilder ($size * 8)
    for ($y = 0; $y -lt $h; $y++) {
        $row = New-Object System.Text.StringBuilder ($w * 8)
        [void]$row.Append("$ESC[$($y + 1);1H")
        $current = ''
        $skipping = $false
        for ($x = 0; $x -lt ($w - 1); $x++) {
            $i = $y * $w + $x
            if ($null -eq $style[$i]) { $skipping = $true; continue }
            if ($skipping) { [void]$row.Append("$ESC[$($y + 1);$($x + 1)H"); $skipping = $false }
            if ($style[$i] -ne $current) { [void]$row.Append($style[$i]); $current = $style[$i] }
            [void]$row.Append($chars[$i])
        }
        $text = $row.ToString()
        if ($text -ne $script:PrevRows[$y]) {
            [void]$sb.Append($text)
            $script:PrevRows[$y] = $text
            if ($coverFrom -ge 0 -and $y -ge $coverFrom -and $y -le $coverTo) { $script:SixelDirty = $true }
        }
    }
    [void]$sb.Append($S_DEF)
    if ($Now.Sixel -and $Now.Title -and $script:SixelDirty -and $script:CoverTop -ge 0) {
        [void]$sb.Append("$ESC[$($script:CoverTop + 1);3H")
        [void]$sb.Append($Now.Sixel)
        $script:SixelDirty = $false
    }
    [Console]::Write($sb.ToString())
}

$script:LastSize = ''
[Console]::Write("$ESC[?25l$ESC[2J")
$lastQuery = [DateTime]::MinValue
$ForceQuery = $false
$Quit = $false
try {
    while (-not $script:Quit) {
        Read-Controls
        if ($script:Quit) { break }
        if ($script:ForceQuery -or ([DateTime]::UtcNow - $lastQuery).TotalMilliseconds -ge 1000) {
            Update-Media
            $lastQuery = [DateTime]::UtcNow
            $script:ForceQuery = $false
        }
        Draw-Frame
        Start-Sleep -Milliseconds $FrameMs
    }
} finally {
    [Console]::Write("$ESC[0m$ESC[?25h$ESC[2J$ESC[H")
}
