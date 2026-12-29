using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

static class Win
{
    [DllImport("winmm.dll")] public static extern uint timeBeginPeriod(uint p);
    [DllImport("winmm.dll")] public static extern uint timeEndPeriod(uint p);
    [DllImport("ntdll.dll")] public static extern int NtQueryTimerResolution(out uint max, out uint min, out uint cur);
    [DllImport("kernel32.dll")] public static extern void Sleep(uint ms);
    [DllImport("kernel32.dll")] public static extern IntPtr GetCurrentThread();
    [DllImport("kernel32.dll")] public static extern UIntPtr SetThreadAffinityMask(IntPtr h, UIntPtr m);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
    [DllImport("avrt.dll", CharSet = CharSet.Unicode)] public static extern IntPtr AvSetMmThreadCharacteristicsW(string t, ref uint i);
    [DllImport("avrt.dll")] public static extern bool AvRevertMmThreadCharacteristics(IntPtr h);
    [DllImport("avrt.dll")] public static extern bool AvQuerySystemResponsiveness(IntPtr h, out uint v);
}

static class Saida
{
    static readonly StringBuilder sb = new StringBuilder("{");
    static bool primeiro = true;
    static void Nome(string n) { if (!primeiro) sb.Append(","); primeiro = false; sb.Append("\"").Append(n).Append("\":"); }
    public static void Num(string n, double v) { Nome(n); sb.Append(double.IsNaN(v) || double.IsInfinity(v) ? "null" : v.ToString("0.######", CultureInfo.InvariantCulture)); }
    public static void Txt(string n, string v) { Nome(n); sb.Append("\"").Append((v ?? "").Replace("\\", "/").Replace("\"", "'").Replace("\r", " ").Replace("\n", " ")).Append("\""); }
    public static void Fim(string arq) { File.WriteAllText(arq, sb.ToString() + "}"); }
}

static class Est
{
    public static double Pct(List<double> v, double p)
    {
        if (v.Count == 0) return double.NaN;
        double i = p * (v.Count - 1);
        int a = (int)Math.Floor(i), b = Math.Min(a + 1, v.Count - 1);
        return v[a] + (v[b] - v[a]) * (i - a);
    }
    public static double Media(List<double> v, int de, int ate) { double s = 0; for (int i = de; i < ate; i++) s += v[i]; return ate > de ? s / (ate - de) : double.NaN; }
    public static void Gravar(string pre, List<double> v)
    {
        v.Sort();
        Saida.Num(pre + "_n", v.Count);
        Saida.Num(pre + "_media", Media(v, 0, v.Count));
        Saida.Num(pre + "_p50", Pct(v, 0.5));
        Saida.Num(pre + "_p95", Pct(v, 0.95));
        Saida.Num(pre + "_p99", Pct(v, 0.99));
        Saida.Num(pre + "_p999", Pct(v, 0.999));
        Saida.Num(pre + "_max", v.Count > 0 ? v[v.Count - 1] : double.NaN);
    }
}

class Janela : Form
{
    public Janela()
    {
        Text = "carga"; Width = 800; Height = 600; StartPosition = FormStartPosition.CenterScreen; BackColor = Color.Black; TopMost = true;
    }
}

static class Programa
{
    static readonly double MS = 1000.0 / Stopwatch.Frequency;
    static volatile uint lixo;
    static volatile bool parar;

    static void Trabalho(int n)
    {
        uint x = 2463534242u;
        for (int i = 0; i < n; i++) { x ^= x << 13; x ^= x >> 17; x ^= x << 5; }
        lixo = x;
    }

    static void Temporizador()
    {
        uint a, b, c;
        Win.NtQueryTimerResolution(out a, out b, out c);
        Saida.Num("timer_max_ms", a / 10000.0); Saida.Num("timer_min_ms", b / 10000.0); Saida.Num("timer_inicial_ms", c / 10000.0);
        List<double> v = new List<double>();
        for (int i = 0; i < 400; i++) { long t = Stopwatch.GetTimestamp(); Win.Sleep(1); v.Add((Stopwatch.GetTimestamp() - t) * MS); }
        Est.Gravar("sleep1_padrao_ms", v);
        Win.timeBeginPeriod(1);
        Win.Sleep(50);
        Win.NtQueryTimerResolution(out a, out b, out c);
        Saida.Num("timer_com_pedido_ms", c / 10000.0);
        v = new List<double>();
        for (int i = 0; i < 3000; i++) { long t = Stopwatch.GetTimestamp(); Win.Sleep(1); v.Add((Stopwatch.GetTimestamp() - t) * MS); }
        Est.Gravar("sleep1_1ms_ms", v);
        Win.timeEndPeriod(1);
    }

    static void Despertar()
    {
        AutoResetEvent ida = new AutoResetEvent(false), volta = new AutoResetEvent(false);
        int n = 20000;
        Thread t = new Thread(delegate() { Win.SetThreadAffinityMask(Win.GetCurrentThread(), (UIntPtr)4u); for (int i = 0; i < n; i++) { ida.WaitOne(); volta.Set(); } });
        t.IsBackground = true; t.Start();
        Win.SetThreadAffinityMask(Win.GetCurrentThread(), (UIntPtr)2u);
        List<double> v = new List<double>();
        for (int i = 0; i < n; i++) { long a = Stopwatch.GetTimestamp(); ida.Set(); volta.WaitOne(); v.Add((Stopwatch.GetTimestamp() - a) * MS * 1000); }
        t.Join();
        Win.SetThreadAffinityMask(Win.GetCurrentThread(), (UIntPtr)15u);
        Est.Gravar("troca_thread_us", v);
    }

    static void Memoria()
    {
        int n = 64 * 1024 * 1024 / 64;
        int passo = 16;
        int[] m = new int[n * passo];
        int[] ordem = new int[n];
        for (int i = 0; i < n; i++) ordem[i] = i;
        Random r = new Random(7);
        for (int i = n - 1; i > 0; i--) { int j = r.Next(i + 1); int x = ordem[i]; ordem[i] = ordem[j]; ordem[j] = x; }
        for (int i = 0; i < n; i++) m[ordem[i] * passo] = ordem[(i + 1) % n] * passo;
        ordem = null;
        int p = 0;
        for (int i = 0; i < n; i++) p = m[p];
        double melhor = double.MaxValue, soma = 0;
        for (int k = 0; k < 5; k++)
        {
            long t = Stopwatch.GetTimestamp();
            for (int i = 0; i < 4000000; i++) p = m[p];
            double ns = (Stopwatch.GetTimestamp() - t) * MS * 1e6 / 4000000;
            soma += ns; if (ns < melhor) melhor = ns;
        }
        lixo = (uint)p;
        Saida.Num("memoria_latencia_ns", soma / 5); Saida.Num("memoria_latencia_min_ns", melhor);
        byte[] a = new byte[128 * 1024 * 1024], b = new byte[128 * 1024 * 1024];
        Buffer.BlockCopy(a, 0, b, 0, a.Length);
        long t2 = Stopwatch.GetTimestamp();
        for (int k = 0; k < 12; k++) Buffer.BlockCopy(a, 0, b, 0, a.Length);
        Saida.Num("memoria_copia_gbs", 12.0 * a.Length / 1e9 / ((Stopwatch.GetTimestamp() - t2) * MS / 1000));
    }

    static void Processos()
    {
        string cmd = Environment.GetEnvironmentVariable("ComSpec");
        List<double> v = new List<double>();
        for (int i = 0; i < 120; i++)
        {
            ProcessStartInfo s = new ProcessStartInfo(cmd, "/d /c exit"); s.UseShellExecute = false; s.CreateNoWindow = true;
            long t = Stopwatch.GetTimestamp();
            using (Process p = Process.Start(s)) p.WaitForExit();
            if (i >= 10) v.Add((Stopwatch.GetTimestamp() - t) * MS);
        }
        Est.Gravar("abrir_processo_ms", v);
        string d = Path.Combine(Path.GetTempPath(), "carga_arq");
        Directory.CreateDirectory(d);
        byte[] dados = new byte[4096];
        long t2 = Stopwatch.GetTimestamp();
        for (int i = 0; i < 2000; i++) File.WriteAllBytes(Path.Combine(d, "a" + i + ".bin"), dados);
        Saida.Num("criar_2000_arquivos_ms", (Stopwatch.GetTimestamp() - t2) * MS);
        t2 = Stopwatch.GetTimestamp();
        for (int i = 0; i < 2000; i++) lixo = (uint)File.ReadAllBytes(Path.Combine(d, "a" + i + ".bin")).Length;
        Saida.Num("ler_2000_arquivos_ms", (Stopwatch.GetTimestamp() - t2) * MS);
        t2 = Stopwatch.GetTimestamp();
        Directory.Delete(d, true);
        Saida.Num("apagar_2000_arquivos_ms", (Stopwatch.GetTimestamp() - t2) * MS);
    }

    static void Quadros(string pre, int segundos, bool carga, bool mmcss)
    {
        Process f = null;
        if (carga)
        {
            ProcessStartInfo s = new ProcessStartInfo(Process.GetCurrentProcess().MainModule.FileName, "fundo 4 " + (segundos + 4)); s.UseShellExecute = false; s.CreateNoWindow = true;
            f = Process.Start(s);
            Win.Sleep(1500);
        }
        AutoResetEvent pronto = new AutoResetEvent(false), feito = new AutoResetEvent(false);
        parar = false;
        Thread render = new Thread(delegate()
        {
            uint ix = 0; IntPtr h = mmcss ? Win.AvSetMmThreadCharacteristicsW("Games", ref ix) : IntPtr.Zero;
            while (true) { pronto.WaitOne(); if (parar) break; Trabalho(1200000); feito.Set(); }
            if (h != IntPtr.Zero) Win.AvRevertMmThreadCharacteristics(h);
        });
        render.IsBackground = true; render.Start();
        List<double> v = new List<double>();
        double resposta = double.NaN;
        Thread jogo = new Thread(delegate()
        {
            uint ix = 0; IntPtr h = mmcss ? Win.AvSetMmThreadCharacteristicsW("Games", ref ix) : IntPtr.Zero;
            if (h != IntPtr.Zero) { uint r; if (Win.AvQuerySystemResponsiveness(h, out r)) resposta = r; }
            long ini = Stopwatch.GetTimestamp(), ant = ini;
            int k = 0;
            while ((ant - ini) * MS < segundos * 1000.0)
            {
                Trabalho(1800000);
                pronto.Set();
                feito.WaitOne();
                long ag = Stopwatch.GetTimestamp();
                if (k++ > 20) v.Add((ag - ant) * MS);
                ant = ag;
            }
            if (h != IntPtr.Zero) Win.AvRevertMmThreadCharacteristics(h);
        });
        jogo.Start(); jogo.Join();
        parar = true; pronto.Set(); render.Join();
        if (f != null) { f.WaitForExit(); f.Dispose(); }
        List<double> o = new List<double>(v); o.Sort();
        double media = Est.Media(o, 0, o.Count);
        int n1 = Math.Max(1, o.Count / 100), n01 = Math.Max(1, o.Count / 1000);
        Saida.Num(pre + "_quadros", o.Count);
        Saida.Num(pre + "_fps_medio", 1000 / media);
        Saida.Num(pre + "_fps_1pc", 1000 / Est.Media(o, o.Count - n1, o.Count));
        Saida.Num(pre + "_fps_01pc", 1000 / Est.Media(o, o.Count - n01, o.Count));
        Saida.Num(pre + "_ms_p50", Est.Pct(o, 0.5));
        Saida.Num(pre + "_ms_p99", Est.Pct(o, 0.99));
        Saida.Num(pre + "_ms_max", o[o.Count - 1]);
        if (mmcss) Saida.Num(pre + "_resposta_mmcss", resposta);
    }

    static byte[] Ler(Socket s, int n) { byte[] b = new byte[n]; int i = 0; while (i < n) { int r = s.Receive(b, i, n - i, SocketFlags.None); if (r <= 0) throw new IOException("fim"); i += r; } return b; }

    static Socket Ligar(string ip, char modo, bool semNagle)
    {
        Socket s = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
        s.NoDelay = semNagle; s.ReceiveTimeout = 15000; s.SendTimeout = 15000;
        s.Connect(IPAddress.Parse(ip), 7701);
        s.Send(new byte[] { (byte)modo });
        return s;
    }

    static double Vazao(string ip, char modo, double seg)
    {
        using (Socket s = Ligar(ip, modo, false))
        {
            byte[] b = new byte[65536]; long tot = 0; long t = Stopwatch.GetTimestamp();
            while ((Stopwatch.GetTimestamp() - t) * MS < seg * 1000) { int r = modo == 'D' ? s.Receive(b) : s.Send(b); if (r <= 0) break; tot += r; }
            return tot * 8 / 1e6 / ((Stopwatch.GetTimestamp() - t) * MS / 1000);
        }
    }

    static void Rede(string ip)
    {
        byte[] p = new byte[32];
        List<double> v = new List<double>();
        using (Socket s = Ligar(ip, 'E', true)) for (int i = 0; i < 4000; i++) { long t = Stopwatch.GetTimestamp(); s.Send(p); Ler(s, 32); if (i > 50) v.Add((Stopwatch.GetTimestamp() - t) * MS * 1000); }
        Est.Gravar("tcp_rtt_us", v);
        v = new List<double>();
        using (Socket s = Ligar(ip, 'W', false)) for (int i = 0; i < 150; i++) { long t = Stopwatch.GetTimestamp(); s.Send(p, 16, SocketFlags.None); s.Send(p, 16, SocketFlags.None); Ler(s, 32); if (i > 5) v.Add((Stopwatch.GetTimestamp() - t) * MS); }
        Est.Gravar("tcp_duas_escritas_nagle_ms", v);
        v = new List<double>();
        using (Socket s = Ligar(ip, 'R', true)) for (int i = 0; i < 150; i++) { long t = Stopwatch.GetTimestamp(); s.Send(new byte[] { 1 }); Ler(s, 32); if (i > 5) v.Add((Stopwatch.GetTimestamp() - t) * MS); }
        Est.Gravar("tcp_ack_atrasado_ms", v);
        v = new List<double>();
        int perdidos = 0; double ant = double.NaN, jit = 0; int nj = 0;
        using (Socket s = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp))
        {
            s.ReceiveTimeout = 500; s.Connect(IPAddress.Parse(ip), 7702);
            byte[] q = new byte[64];
            for (int i = 0; i < 4000; i++)
            {
                BitConverter.GetBytes(i).CopyTo(p, 0);
                long t = Stopwatch.GetTimestamp(); s.Send(p);
                bool ok = false;
                try { while (true) { int r = s.Receive(q); if (r >= 4 && BitConverter.ToInt32(q, 0) == i) { ok = true; break; } } } catch (SocketException) { }
                if (!ok) { perdidos++; continue; }
                double us = (Stopwatch.GetTimestamp() - t) * MS * 1000;
                if (i > 50) { v.Add(us); if (!double.IsNaN(ant)) { jit += Math.Abs(us - ant); nj++; } ant = us; }
            }
        }
        Est.Gravar("udp_rtt_us", v); Saida.Num("udp_jitter_us", nj > 0 ? jit / nj : double.NaN); Saida.Num("udp_perdidos", perdidos);
        Saida.Num("tcp_download_mbps", Vazao(ip, 'D', 5)); Saida.Num("tcp_upload_mbps", Vazao(ip, 'U', 5));
        parar = false;
        Thread mm = new Thread(delegate() { uint ix = 0; IntPtr h = Win.AvSetMmThreadCharacteristicsW("Pro Audio", ref ix); while (!parar) { Trabalho(20000); Win.Sleep(1); } if (h != IntPtr.Zero) Win.AvRevertMmThreadCharacteristics(h); });
        mm.IsBackground = true; mm.Start(); Win.Sleep(300);
        Saida.Num("tcp_download_com_mmcss_mbps", Vazao(ip, 'D', 5));
        parar = true; mm.Join();
    }

    static int Fundo(int n, int seg)
    {
        long t = Stopwatch.GetTimestamp();
        Thread[] v = new Thread[n];
        for (int i = 0; i < n; i++) { v[i] = new Thread(delegate() { while ((Stopwatch.GetTimestamp() - t) * MS < seg * 1000.0) Trabalho(100000); }); v[i].Start(); }
        for (int i = 0; i < n; i++) v[i].Join();
        return 0;
    }

    static void Tentar(string nome, ThreadStart f) { try { f(); } catch (Exception e) { Saida.Txt("erro_" + nome, e.GetType().Name + ": " + e.Message); } }

    [STAThread]
    static int Main(string[] a)
    {
        if (a.Length > 0 && a[0] == "fundo") return Fundo(int.Parse(a[1]), int.Parse(a[2]));
        string arq = a[0], ip = a.Length > 1 ? a[1] : "", quais = a.Length > 2 ? a[2] : "tdmpqr";
        Janela j = new Janela();
        Thread t = new Thread(delegate()
        {
            Win.Sleep(1500);
            bool frente = false;
            for (int i = 0; i < 20 && !frente; i++)
            {
                j.Invoke(new MethodInvoker(delegate() { Win.keybd_event(0x12, 0, 0, UIntPtr.Zero); Win.keybd_event(0x12, 0, 2, UIntPtr.Zero); j.Activate(); Win.SetForegroundWindow(j.Handle); }));
                Win.Sleep(300);
                j.Invoke(new MethodInvoker(delegate() { frente = Win.GetForegroundWindow() == j.Handle; }));
            }
            Saida.Num("em_primeiro_plano", frente ? 1 : 0);
            if (quais.IndexOf('t') >= 0) Tentar("temporizador", Temporizador);
            if (quais.IndexOf('d') >= 0) Tentar("despertar", Despertar);
            if (quais.IndexOf('m') >= 0) Tentar("memoria", Memoria);
            if (quais.IndexOf('p') >= 0) Tentar("processos", Processos);
            if (quais.IndexOf('q') >= 0)
            {
                Tentar("quadros_livre", delegate() { Quadros("livre", 10, false, false); });
                Tentar("quadros_carga", delegate() { Quadros("carga", 12, true, false); });
                Tentar("quadros_mmcss", delegate() { Quadros("carga_mmcss", 12, true, true); });
            }
            if (quais.IndexOf('r') >= 0 && ip != "") Tentar("rede", delegate() { Rede(ip); });
            bool ainda = false;
            j.Invoke(new MethodInvoker(delegate() { ainda = Win.GetForegroundWindow() == j.Handle; }));
            Saida.Num("em_primeiro_plano_fim", ainda ? 1 : 0);
            Saida.Fim(arq);
            j.BeginInvoke(new MethodInvoker(delegate() { j.Close(); }));
        });
        t.IsBackground = true;
        j.Shown += delegate { t.Start(); };
        Application.Run(j);
        return 0;
    }
}
