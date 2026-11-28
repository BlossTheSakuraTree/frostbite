using System;
using System.Diagnostics;
using System.Net.WebSockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

static class FrostGlide
{
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)]
    struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam; public IntPtr lParam; public uint time; public POINT pt; }
    [StructLayout(LayoutKind.Sequential)]
    struct MONITORINFO { public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags; }

    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32.dll")] static extern int GetMessage(out MSG msg, IntPtr h, uint min, uint max);
    [DllImport("user32.dll")] static extern bool PostThreadMessage(uint threadId, uint msg, IntPtr w, IntPtr l);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint flags);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO mi);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("winmm.dll")] static extern uint timeBeginPeriod(uint ms);

    const uint MOD_ALT = 0x1, MOD_SHIFT = 0x4;
    const uint VK_LEFT = 0x25, VK_UP = 0x26, VK_RIGHT = 0x27, VK_DOWN = 0x28;
    const uint WM_HOTKEY = 0x312, WM_QUIT = 0x12;
    const uint SWP_NOSIZE = 0x1, SWP_NOZORDER = 0x4, SWP_NOACTIVATE = 0x10;

    const int Step = 140;
    const double DurationMs = 180;
    const int Margin = 8;

    static readonly object Gate = new object();
    static IntPtr animWindow = IntPtr.Zero;
    static double fromX, fromY, toX, toY, curX, curY;
    static Stopwatch animClock = new Stopwatch();
    static bool animating = false;
    static readonly AutoResetEvent Wake = new AutoResetEvent(false);

    static IntPtr floatCacheWindow = IntPtr.Zero;
    static bool floatCacheValue = false;
    static long floatCacheTick = 0;

    static int Main(string[] args)
    {
        if (args.Length > 0 && args[0] == "--stop")
        {
            foreach (Process p in Process.GetProcessesByName("frost-glide"))
                if (p.Id != Process.GetCurrentProcess().Id) { try { p.Kill(); } catch { } }
            return 0;
        }

        bool created;
        using (Mutex single = new Mutex(true, "FrostGlideDaemon", out created))
        {
            if (!created) return 0;
            timeBeginPeriod(1);

            Thread anim = new Thread(AnimationLoop);
            anim.IsBackground = true;
            anim.Start();

            uint mods = MOD_ALT | MOD_SHIFT;
            RegisterHotKey(IntPtr.Zero, 1, mods, VK_LEFT);
            RegisterHotKey(IntPtr.Zero, 2, mods, VK_RIGHT);
            RegisterHotKey(IntPtr.Zero, 3, mods, VK_UP);
            RegisterHotKey(IntPtr.Zero, 4, mods, VK_DOWN);

            MSG msg;
            while (GetMessage(out msg, IntPtr.Zero, 0, 0) > 0)
            {
                if (msg.message != WM_HOTKEY) continue;
                int id = msg.wParam.ToInt32();
                string dir = id == 1 ? "left" : id == 2 ? "right" : id == 3 ? "up" : "down";
                try { OnPress(dir); } catch { }
            }
            for (int i = 1; i <= 4; i++) UnregisterHotKey(IntPtr.Zero, i);
        }
        return 0;
    }

    static void OnPress(string dir)
    {
        IntPtr h = GetForegroundWindow();
        if (h == IntPtr.Zero) return;

        if (!IsFloating(h))
        {
            GlazeCommand("command move --direction " + dir);
            return;
        }

        int dx = 0, dy = 0;
        if (dir == "left") dx = -Step; else if (dir == "right") dx = Step;
        else if (dir == "up") dy = -Step; else dy = Step;

        RECT r;
        if (!GetWindowRect(h, out r)) return;
        int w = r.Right - r.Left, ht = r.Bottom - r.Top;
        MONITORINFO mi = new MONITORINFO();
        mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
        GetMonitorInfo(MonitorFromWindow(h, 2), ref mi);

        lock (Gate)
        {
            double baseX = r.Left, baseY = r.Top;
            if (animating && animWindow == h) { baseX = toX; baseY = toY; fromX = curX; fromY = curY; }
            else { fromX = r.Left; fromY = r.Top; curX = fromX; curY = fromY; }

            toX = Clamp(baseX + dx, mi.rcWork.Left + Margin, mi.rcWork.Right - w - Margin);
            toY = Clamp(baseY + dy, mi.rcWork.Top + Margin, mi.rcWork.Bottom - ht - Margin);
            animWindow = h;
            animClock.Restart();
            animating = true;
        }
        Wake.Set();
    }

    static void AnimationLoop()
    {
        while (true)
        {
            Wake.WaitOne();
            while (true)
            {
                IntPtr h; int x, y; bool done;
                lock (Gate)
                {
                    if (!animating) break;
                    h = animWindow;
                    double t = Math.Min(1.0, animClock.Elapsed.TotalMilliseconds / DurationMs);
                    double e = 1 - Math.Pow(1 - t, 3);
                    curX = fromX + (toX - fromX) * e;
                    curY = fromY + (toY - fromY) * e;
                    x = (int)Math.Round(curX); y = (int)Math.Round(curY);
                    done = t >= 1.0;
                    if (done) animating = false;
                }
                if (!IsWindow(h)) { lock (Gate) { animating = false; } break; }
                SetWindowPos(h, IntPtr.Zero, x, y, 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
                if (done) break;
                Thread.Sleep(4);
            }
        }
    }

    static double Clamp(double v, double lo, double hi)
    {
        if (hi < lo) return lo;
        return v < lo ? lo : (v > hi ? hi : v);
    }

    static ClientWebSocket socket;

    static bool IsFloating(IntPtr h)
    {
        long now = Environment.TickCount;
        if (h == floatCacheWindow && now - floatCacheTick < 1500) return floatCacheValue;
        string json = GlazeCommand("query focused");
        bool floating = json == null ||
            Regex.IsMatch(json, "\"state\"\\s*:\\s*\\{\\s*\"type\"\\s*:\\s*\"floating\"");
        floatCacheWindow = h; floatCacheValue = floating; floatCacheTick = now;
        return floating;
    }

    static string GlazeCommand(string text)
    {
        for (int attempt = 0; attempt < 2; attempt++)
        {
            try
            {
                if (socket == null || socket.State != WebSocketState.Open)
                {
                    if (socket != null) socket.Dispose();
                    socket = new ClientWebSocket();
                    if (!socket.ConnectAsync(new Uri("ws://localhost:6123"), CancellationToken.None).Wait(1000))
                    { socket = null; return null; }
                }
                byte[] outBytes = Encoding.UTF8.GetBytes(text);
                socket.SendAsync(new ArraySegment<byte>(outBytes), WebSocketMessageType.Text, true, CancellationToken.None).Wait(1000);

                for (int n = 0; n < 20; n++)
                {
                    string reply = Receive(1000);
                    if (reply == null) break;
                    if (reply.Contains("\"client_response\"")) return reply;
                }
                return null;
            }
            catch
            {
                if (socket != null) { try { socket.Dispose(); } catch { } }
                socket = null;
            }
        }
        return null;
    }

    static string Receive(int timeoutMs)
    {
        StringBuilder sb = new StringBuilder();
        byte[] buf = new byte[16384];
        while (true)
        {
            var task = socket.ReceiveAsync(new ArraySegment<byte>(buf), CancellationToken.None);
            if (!task.Wait(timeoutMs)) return null;
            WebSocketReceiveResult res = task.Result;
            if (res.MessageType == WebSocketMessageType.Close) return null;
            sb.Append(Encoding.UTF8.GetString(buf, 0, res.Count));
            if (res.EndOfMessage) return sb.ToString();
        }
    }
}
