using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

static class Medidor
{
    [StructLayout(LayoutKind.Sequential)]
    struct PERF { public uint cb; public UIntPtr CommitTotal, CommitLimit, CommitPeak, PhysicalTotal, PhysicalAvailable, SystemCache, KernelTotal, KernelPaged, KernelNonpaged, PageSize; public uint HandleCount, ProcessCount, ThreadCount; }
    [DllImport("psapi.dll", SetLastError = true)] static extern bool GetPerformanceInfo(out PERF p, uint cb);
    [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    [DllImport("kernel32.dll")] static extern ulong GetTickCount64();
    [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int c, IntPtr b, int n, out int r);
    [DllImport("ntdll.dll")] static extern int RtlAdjustPrivilege(int p, bool on, bool thread, out bool old);
    [DllImport("ntdll.dll")] static extern int NtQueryTimerResolution(out uint max, out uint min, out uint cur);

    static readonly StringBuilder sb = new StringBuilder("{");
    static bool primeiro = true;
    static void Nome(string n) { if (!primeiro) sb.Append(","); primeiro = false; sb.Append("\"").Append(n).Append("\":"); }
    static void Num(string n, double v) { Nome(n); sb.Append(double.IsNaN(v) || double.IsInfinity(v) ? "null" : v.ToString("0.######", CultureInfo.InvariantCulture)); }

    static byte[] Sis(int classe, int tam)
    {
        IntPtr b = Marshal.AllocHGlobal(tam);
        try { int r; int s = NtQuerySystemInformation(classe, b, tam, out r); if (s != 0) return null; byte[] o = new byte[r]; Marshal.Copy(b, o, 0, r); return o; }
        finally { Marshal.FreeHGlobal(b); }
    }

    static ulong[] Trocas(int cpus)
    {
        byte[] a = Sis(23, 24 * cpus); byte[] b = Sis(8, 48 * cpus);
        ulong[] r = new ulong[5];
        if (a != null) for (int i = 0; i < a.Length / 24; i++) { r[0] += BitConverter.ToUInt32(a, i * 24); r[1] += BitConverter.ToUInt32(a, i * 24 + 4); }
        if (b != null) for (int i = 0; i < b.Length / 48; i++) { r[2] += BitConverter.ToUInt32(b, i * 48 + 40); r[3] += BitConverter.ToUInt64(b, i * 48 + 24); r[4] += BitConverter.ToUInt64(b, i * 48 + 32); }
        return r;
    }

    class P { public string Nome; public double Cpu; public long Ws; public long Priv; public int Id; }

    static Dictionary<int, P> Processos()
    {
        Dictionary<int, P> d = new Dictionary<int, P>();
        foreach (Process p in Process.GetProcesses())
        {
            P x = new P(); x.Id = p.Id; x.Nome = p.ProcessName;
            try { x.Cpu = p.TotalProcessorTime.TotalMilliseconds; } catch { x.Cpu = double.NaN; }
            try { x.Ws = p.WorkingSet64; x.Priv = p.PrivateMemorySize64; } catch { }
            d[p.Id] = x; p.Dispose();
        }
        return d;
    }

    static int Main(string[] a)
    {
        int seg = int.Parse(a[0]);
        bool old; RtlAdjustPrivilege(13, true, false, out old); RtlAdjustPrivilege(20, true, false, out old);
        int cpus = Environment.ProcessorCount;
        Num("ligado_ha_s", GetTickCount64() / 1000.0);
        Dictionary<int, P> p0 = Processos();
        long i0, k0, u0, i1, k1, u1;
        ulong[] t0 = Trocas(cpus);
        GetSystemTimes(out i0, out k0, out u0);
        Stopwatch w = Stopwatch.StartNew();
        double[] s = new double[9]; int n = 0; double pag = 4096, total = 0, usoMin = double.MaxValue, usoMax = 0;
        while (w.Elapsed.TotalSeconds < seg)
        {
            PERF f; if (GetPerformanceInfo(out f, (uint)Marshal.SizeOf(typeof(PERF))))
            {
                pag = (double)f.PageSize.ToUInt64(); total = f.PhysicalTotal.ToUInt64() * pag;
                double uso = total - f.PhysicalAvailable.ToUInt64() * pag;
                s[0] += uso; s[1] += f.CommitTotal.ToUInt64() * pag; s[2] += f.SystemCache.ToUInt64() * pag; s[3] += f.KernelPaged.ToUInt64() * pag; s[4] += f.KernelNonpaged.ToUInt64() * pag; s[5] += f.HandleCount; s[6] += f.ProcessCount; s[7] += f.ThreadCount; n++;
                if (uso < usoMin) usoMin = uso; if (uso > usoMax) usoMax = uso;
            }
            Thread.Sleep(1000);
        }
        GetSystemTimes(out i1, out k1, out u1);
        ulong[] t1 = Trocas(cpus);
        double dt = w.Elapsed.TotalSeconds;
        Dictionary<int, P> p1 = Processos();
        double tot = (k1 - k0) + (u1 - u0);
        Num("janela_s", dt); Num("cpu_pct", 100.0 * (tot - (i1 - i0)) / tot);
        Num("ram_total_mb", total / 1048576); Num("ram_uso_mb", s[0] / n / 1048576); Num("ram_uso_min_mb", usoMin / 1048576); Num("ram_uso_max_mb", usoMax / 1048576);
        Num("commit_mb", s[1] / n / 1048576); Num("cache_mb", s[2] / n / 1048576); Num("pool_paginado_mb", s[3] / n / 1048576); Num("pool_nao_paginado_mb", s[4] / n / 1048576);
        Num("handles", s[5] / n); Num("processos", s[6] / n); Num("threads", s[7] / n);
        Num("trocas_contexto_s", (t1[0] - t0[0]) / dt); Num("dpc_s", (t1[1] - t0[1]) / dt); Num("interrupcoes_s", (t1[2] - t0[2]) / dt); Num("tempo_dpc_pct", (t1[3] - t0[3]) / 1e5 / dt / cpus); Num("tempo_interrupcao_pct", (t1[4] - t0[4]) / 1e5 / dt / cpus);
        byte[] m = Sis(80, 8 * 22);
        if (m != null && m.Length >= 8 * 13)
        {
            Num("mem_livre_mb", (BitConverter.ToUInt64(m, 0) + BitConverter.ToUInt64(m, 8)) * pag / 1048576); Num("mem_modificada_mb", (BitConverter.ToUInt64(m, 16) + BitConverter.ToUInt64(m, 24)) * pag / 1048576);
            ulong e = 0; for (int i = 0; i < 8; i++) e += BitConverter.ToUInt64(m, 40 + 8 * i); Num("mem_espera_mb", e * pag / 1048576);
        }
        uint x, y, z; NtQueryTimerResolution(out x, out y, out z); Num("timer_atual_ms", z / 10000.0);
        List<P> l = new List<P>();
        foreach (KeyValuePair<int, P> q in p1) { P b; P c = new P(); c.Id = q.Key; c.Nome = q.Value.Nome; c.Ws = q.Value.Ws; c.Priv = q.Value.Priv; c.Cpu = p0.TryGetValue(q.Key, out b) && b.Nome == q.Value.Nome ? q.Value.Cpu - b.Cpu : q.Value.Cpu; l.Add(c); }
        l.Sort(delegate(P c, P d) { return d.Priv.CompareTo(c.Priv); });
        Nome("lista"); sb.Append("[");
        for (int i = 0; i < l.Count; i++) { if (i > 0) sb.Append(","); sb.Append("[\"").Append(l[i].Nome.Replace("\"", "'").Replace("\\", "/")).Append("\",").Append((l[i].Ws / 1048576.0).ToString("0.#", CultureInfo.InvariantCulture)).Append(",").Append((l[i].Priv / 1048576.0).ToString("0.#", CultureInfo.InvariantCulture)).Append(",").Append(double.IsNaN(l[i].Cpu) ? "null" : l[i].Cpu.ToString("0", CultureInfo.InvariantCulture)).Append("]"); }
        sb.Append("]}");
        File.WriteAllText(a[1], sb.ToString());
        return 0;
    }
}
