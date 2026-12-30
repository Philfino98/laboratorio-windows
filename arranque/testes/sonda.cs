using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

static class Sonda
{
    [StructLayout(LayoutKind.Sequential)]
    struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)]
    struct MI { public int cb; public RECT m, w; public uint f; }
    delegate bool F(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(F f, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out int p);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] static extern IntPtr GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfoW(IntPtr m, ref MI i);
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int n);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint a, bool h, int p);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageNameW(IntPtr h, uint f, StringBuilder s, ref int n);
    [DllImport("kernel32.dll")] static extern uint GetPriorityClass(IntPtr h);
    [DllImport("advapi32.dll")] static extern bool OpenProcessToken(IntPtr p, uint a, out IntPtr t);
    [DllImport("advapi32.dll")] static extern bool GetTokenInformation(IntPtr t, int c, out int v, int n, out int r);

    static string J(string s)
    {
        StringBuilder b = new StringBuilder("\"");
        foreach (char c in s) { if (c == '"' || c == '\\') b.Append('\\').Append(c); else if (c < 32 || c > 126) b.Append("\\u").Append(((int)c).ToString("x4")); else b.Append(c); }
        return b.Append('"').ToString();
    }

    static int Elevado(IntPtr h)
    {
        IntPtr t;
        if (!OpenProcessToken(h, 8, out t)) return -1;
        int v, r;
        bool ok = GetTokenInformation(t, 20, out v, 4, out r);
        CloseHandle(t);
        return ok ? v : -1;
    }

    static string Processo(int pid)
    {
        IntPtr h = OpenProcess(0x1000, false, pid);
        if (h == IntPtr.Zero) return "\"exe\":\"\",\"elevado\":-1,\"prioridade\":0";
        StringBuilder s = new StringBuilder(1024);
        int n = 1024;
        QueryFullProcessImageNameW(h, 0, s, ref n);
        string r = "\"exe\":" + J(s.ToString()) + ",\"elevado\":" + Elevado(h) + ",\"prioridade\":" + GetPriorityClass(h);
        CloseHandle(h);
        return r;
    }

    static void Main(string[] a)
    {
        try { SetProcessDpiAwarenessContext(new IntPtr(-4)); } catch (Exception) { }
        List<string> l = new List<string>();
        IntPtr frente = GetForegroundWindow();
        EnumWindows(delegate (IntPtr h, IntPtr x)
        {
            StringBuilder t = new StringBuilder(300), c = new StringBuilder(300);
            GetWindowTextW(h, t, 300);
            GetClassNameW(h, c, 300);
            bool v = IsWindowVisible(h);
            int pid, cam;
            GetWindowThreadProcessId(h, out pid);
            string proc = Processo(pid);
            if (!v && t.Length == 0 && proc.IndexOf("conhost") < 0 && proc.IndexOf("cmd.exe") < 0) return true;
            RECT r;
            GetWindowRect(h, out r);
            MI m = new MI();
            m.cb = Marshal.SizeOf(typeof(MI));
            GetMonitorInfoW(MonitorFromWindow(h, 2), ref m);
            DwmGetWindowAttribute(h, 14, out cam, 4);
            long s = GetWindowLong(h, -16).ToInt64();
            l.Add("{\"titulo\":" + J(t.ToString()) + ",\"classe\":" + J(c.ToString()) + ",\"pid\":" + pid + "," + proc + ",\"visivel\":" + (v ? 1 : 0) + ",\"camuflada\":" + cam + ",\"maximizada\":" + (IsZoomed(h) ? 1 : 0) + ",\"minimizada\":" + (IsIconic(h) ? 1 : 0) + ",\"frente\":" + (h == frente ? 1 : 0) + ",\"moldura\":" + ((s & 0xC00000) == 0xC00000 ? 1 : 0) + ",\"area\":[" + r.L + "," + r.T + "," + r.R + "," + r.B + "],\"tela\":[" + m.m.L + "," + m.m.T + "," + m.m.R + "," + m.m.B + "],\"trabalho\":[" + m.w.L + "," + m.w.T + "," + m.w.R + "," + m.w.B + "]}");
            return true;
        }, IntPtr.Zero);
        List<string> p = new List<string>();
        foreach (Process q in Process.GetProcessesByName("Arranque"))
        {
            q.Refresh();
            p.Add("{\"pid\":" + q.Id + ",\"sessao\":" + q.SessionId + ",\"memoria_mb\":" + (q.PrivateMemorySize64 / 1048576) + ",\"trabalho_mb\":" + (q.WorkingSet64 / 1048576) + ",\"cpu_s\":" + q.TotalProcessorTime.TotalSeconds.ToString("0.00", System.Globalization.CultureInfo.InvariantCulture) + "," + Processo(q.Id) + "}");
        }
        File.WriteAllText(a[0], "{\"janelas\":[" + string.Join(",", l.ToArray()) + "],\"arranque\":[" + string.Join(",", p.ToArray()) + "]}", new UTF8Encoding(false));
    }
}
