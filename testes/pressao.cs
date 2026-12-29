using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

static unsafe class Pressao
{
    [DllImport("kernel32.dll", SetLastError = true)] static extern IntPtr VirtualAlloc(IntPtr a, UIntPtr n, uint tipo, uint prot);
    [StructLayout(LayoutKind.Sequential)] struct Mem { public uint tam; public uint carga; public ulong ramTotal, ramLivre, commitLimite, commitLivre, vTotal, vLivre, vExt; }
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref Mem m);
    const int PAG = 4096, ALEATORIO = 1400;
    static readonly bool unix = Environment.OSVersion.Platform == PlatformID.Unix;
    static readonly StringBuilder sb = new StringBuilder("{");

    static void Num(string n, double v) { sb.Append(sb.Length > 1 ? "," : "").Append("\"").Append(n).Append("\":").Append(double.IsNaN(v) || double.IsInfinity(v) ? "null" : v.ToString("0.######", CultureInfo.InvariantCulture)); }
    static void Txt(string n, string v) { sb.Append(sb.Length > 1 ? "," : "").Append("\"").Append(n).Append("\":\"").Append(v.Replace("\\", "/").Replace("\"", "'").Replace("\r", " ").Replace("\n", " ")).Append("\""); }

    static byte* Reservar(long bytes)
    {
        if (unix) return (byte*)Marshal.AllocHGlobal(new IntPtr(bytes));
        IntPtr p = VirtualAlloc(IntPtr.Zero, new UIntPtr((ulong)bytes), 0x3000, 4);
        if (p == IntPtr.Zero) throw new OutOfMemoryException("VirtualAlloc " + bytes + " erro " + Marshal.GetLastWin32Error());
        return (byte*)p;
    }

    static void Encher(byte* p, long paginas, ulong semente)
    {
        int nt = Math.Max(1, Math.Min(4, Environment.ProcessorCount));
        Thread[] t = new Thread[nt];
        for (int k = 0; k < nt; k++)
        {
            long de = paginas * k / nt, ate = paginas * (k + 1) / nt;
            ulong s = semente * 2654435761UL + (ulong)k * 40503UL + 1;
            t[k] = new Thread(delegate()
            {
                ulong x = s;
                for (long i = de; i < ate; i++)
                {
                    ulong* q = (ulong*)(p + i * PAG);
                    int j = 0;
                    for (; j < ALEATORIO / 8; j++) { x ^= x << 13; x ^= x >> 7; x ^= x << 17; q[j] = x; }
                    ulong fixo = 0x0101010101010101UL * (ulong)(i & 15);
                    for (; j < PAG / 8; j++) q[j] = fixo;
                }
            });
            t[k].Start();
        }
        foreach (Thread z in t) z.Join();
    }

    static ulong Tocar(byte* p, long paginas)
    {
        ulong s = 0;
        for (long i = 0; i < paginas; i++) s += *(ulong*)(p + i * PAG);
        return s;
    }

    static int Fundo(long mb, ulong semente)
    {
        long n = mb * 256;
        byte* p = Reservar(n * PAG);
        Encher(p, n, semente);
        Console.Out.WriteLine("pronto"); Console.Out.Flush();
        string l; ulong lixo = 0;
        while ((l = Console.In.ReadLine()) != null && l != "sair") { lixo += Tocar(p, n); Console.Out.WriteLine("tocou " + (lixo & 1)); Console.Out.Flush(); }
        return 0;
    }

    static long Contador(string nome)
    {
        if (unix) return 0;
        using (PerformanceCounter c = new PerformanceCounter("Memory", nome, true)) return c.RawValue;
    }

    static double LivreMb()
    {
        if (unix) return 0;
        Mem m = new Mem(); m.tam = (uint)Marshal.SizeOf(typeof(Mem)); GlobalMemoryStatusEx(ref m);
        return m.ramLivre / 1048576.0;
    }

    static double Pct(List<double> v, double p) { double i = p * (v.Count - 1); int a = (int)Math.Floor(i), b = Math.Min(a + 1, v.Count - 1); return v[a] + (v[b] - v[a]) * (i - a); }
    static double Pior(List<double> v, double f) { int n = Math.Max(1, (int)(v.Count * f)); double s = 0; for (int i = v.Count - n; i < v.Count; i++) s += v[i]; return s / n; }

    static void Medir(string saida, long jogoMb, long fundoMb, int segundos)
    {
        double F = 1000.0 / Stopwatch.Frequency;
        Num("livre_antes_mb", LivreMb());
        List<Process> filhos = new List<Process>();
        for (int i = 0; i < 3; i++)
        {
            string eu = Process.GetCurrentProcess().MainModule.FileName;
            if (unix) eu = typeof(Pressao).Assembly.Location;
            ProcessStartInfo si = new ProcessStartInfo(unix ? "mono" : eu, (unix ? eu + " " : "") + "fundo " + fundoMb / 3 + " " + (i + 7));
            si.UseShellExecute = false; si.RedirectStandardInput = true; si.RedirectStandardOutput = true; si.CreateNoWindow = true;
            Process f = Process.Start(si); filhos.Add(f);
            if (f.StandardOutput.ReadLine() != "pronto") throw new Exception("processo de fundo nao iniciou");
        }
        Num("livre_com_fundo_mb", LivreMb());
        Thread.Sleep(5000);
        long li0 = Contador("Pages Input/sec"), lo0 = Contador("Pages Output/sec");
        long n = jogoMb * 256;
        long t0 = Stopwatch.GetTimestamp();
        byte* p = Reservar(n * PAG);
        Encher(p, n, 99);
        Num("carregar_s", (Stopwatch.GetTimestamp() - t0) * F / 1000);
        Num("livre_com_jogo_mb", LivreMb());
        long li1 = Contador("Pages Input/sec"), lo1 = Contador("Pages Output/sec");
        Num("carregar_paginas_lidas", li1 - li0); Num("carregar_paginas_gravadas", lo1 - lo0);
        long quente = n * 2 / 5; ulong x = 88172645463325252UL; ulong lixo = 0;
        List<double> q = new List<double>(100000);
        long ini = Stopwatch.GetTimestamp(), ant = ini;
        while ((ant - ini) * F < segundos * 1000)
        {
            for (int i = 0; i < 3000; i++)
            {
                x ^= x << 13; x ^= x >> 7; x ^= x << 17;
                long pg = (x & 31) == 0 ? quente + (long)((x >> 8) % (ulong)(n - quente)) : (long)((x >> 8) % (ulong)quente);
                ulong* e = (ulong*)(p + pg * PAG) + 1;
                if ((x & 192) == 0) *e = x; else lixo += *e;
            }
            long c = Stopwatch.GetTimestamp();
            while ((Stopwatch.GetTimestamp() - c) * F < 2.0) lixo++;
            long ag = Stopwatch.GetTimestamp(); q.Add((ag - ant) * F); ant = ag;
        }
        long li2 = Contador("Pages Input/sec"), lo2 = Contador("Pages Output/sec");
        double soma = 0; foreach (double z in q) soma += z;
        q.Sort();
        Num("quadros", q.Count); Num("fps_medio", 1000 * q.Count / soma);
        Num("fps_1pc", 1000 / Pior(q, 0.01)); Num("fps_01pc", 1000 / Pior(q, 0.001));
        Num("quadro_p50_ms", Pct(q, 0.5)); Num("quadro_p99_ms", Pct(q, 0.99)); Num("quadro_max_ms", q[q.Count - 1]);
        int lentos = 0; foreach (double z in q) if (z > 33.3) lentos++;
        Num("quadros_acima_33ms", lentos);
        Num("jogo_paginas_lidas", li2 - li1); Num("jogo_paginas_gravadas", lo2 - lo1);
        Num("livre_no_fim_mb", LivreMb());
        double volta = 0;
        foreach (Process f in filhos)
        {
            long a = Stopwatch.GetTimestamp();
            f.StandardInput.WriteLine("tocar"); f.StandardInput.Flush(); f.StandardOutput.ReadLine();
            volta += (Stopwatch.GetTimestamp() - a) * F;
        }
        Num("voltar_ao_fundo_ms", volta);
        Num("voltar_paginas_lidas", Contador("Pages Input/sec") - li2);
        Num("lixo", lixo & 1);
        foreach (Process f in filhos) { try { f.StandardInput.WriteLine("sair"); f.StandardInput.Close(); if (!f.WaitForExit(5000)) f.Kill(); } catch { } }
    }

    static int Main(string[] a)
    {
        if (a[0] == "fundo") return Fundo(long.Parse(a[1]), ulong.Parse(a[2]));
        try { Medir(a[0], long.Parse(a[1]), long.Parse(a[2]), int.Parse(a[3])); }
        catch (Exception e) { Txt("erro", e.GetType().Name + ": " + e.Message); }
        File.WriteAllText(a[0], sb.ToString() + "}");
        return 0;
    }
}
