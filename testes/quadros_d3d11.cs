using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

static class Quadros
{
    [StructLayout(LayoutKind.Sequential)]
    struct Descricao { public int Largura, Altura, TaxaNum, TaxaDen, Formato, Varredura, Escala, Amostras, Qualidade, Uso, Buffers; public IntPtr Janela; public int EmJanela, Troca, Opcoes; }
    [StructLayout(LayoutKind.Sequential)]
    struct Mensagem { public IntPtr Janela; public uint Codigo; public IntPtr W, L; public uint Hora; public int X, Y; }

    [DllImport("d3d11.dll")]
    static extern int D3D11CreateDeviceAndSwapChain(IntPtr adaptador, int driver, IntPtr software, int opcoes, IntPtr niveis, int quantos, int sdk, ref Descricao d, out IntPtr troca, out IntPtr dispositivo, out int nivel, out IntPtr contexto);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateWindowExW(int ex, string classe, string titulo, int estilo, int x, int y, int l, int a, IntPtr pai, IntPtr menu, IntPtr inst, IntPtr p);
    [DllImport("user32.dll")] static extern bool PeekMessageW(out Mensagem m, IntPtr j, uint a, uint b, uint r);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref Mensagem m);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessageW(ref Mensagem m);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr j);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr j);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)] delegate int Apresentar(IntPtr eu, int sincronia, int opcoes);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)] delegate int PegarBuffer(IntPtr eu, int i, ref Guid id, out IntPtr o);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)] delegate int CriarAlvo(IntPtr eu, IntPtr recurso, IntPtr desc, out IntPtr alvo);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)] delegate void Limpar(IntPtr eu, IntPtr alvo, [MarshalAs(UnmanagedType.LPArray, SizeConst = 4)] float[] cor);

    static T Metodo<T>(IntPtr o, int i) { return (T)(object)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(o), i * IntPtr.Size), typeof(T)); }

    static int Main(string[] a)
    {
        int sincronia = a.Length > 0 ? int.Parse(a[0]) : 1;
        IntPtr j = CreateWindowExW(0, "STATIC", "Animacao", 0x10CF0000, 60, 60, 900, 600, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
        if (j == IntPtr.Zero) { Console.WriteLine("janela: erro " + Marshal.GetLastWin32Error()); return 2; }
        SetForegroundWindow(j);
        IntPtr troca = IntPtr.Zero, disp = IntPtr.Zero, ctx = IntPtr.Zero;
        int nivel = 0, r = -1, usado = 0, modo = 0;
        foreach (int driver in new int[] { 1, 5 })
        {
            foreach (int efeito in new int[] { 4, 0 })
            {
                Descricao d = new Descricao();
                d.Largura = 880; d.Altura = 560; d.Formato = 87; d.Amostras = 1; d.Uso = 32; d.Buffers = 2; d.Janela = j; d.EmJanela = 1; d.Troca = efeito;
                r = D3D11CreateDeviceAndSwapChain(IntPtr.Zero, driver, IntPtr.Zero, 0, IntPtr.Zero, 0, 7, ref d, out troca, out disp, out nivel, out ctx);
                Console.WriteLine("driver " + driver + " troca " + efeito + ": 0x" + r.ToString("X8"));
                if (r >= 0) { usado = driver; modo = efeito; break; }
            }
            if (r >= 0) break;
        }
        if (r < 0) return 3;
        Guid textura = new Guid("6f15aaf2-d208-4e89-9ab4-489535d34f9c");
        IntPtr buf, alvo;
        int r1 = Metodo<PegarBuffer>(troca, 9)(troca, 0, ref textura, out buf);
        int r2 = Metodo<CriarAlvo>(disp, 9)(disp, buf, IntPtr.Zero, out alvo);
        Console.WriteLine("nivel 0x" + nivel.ToString("X") + " driver " + usado + " troca " + modo + " buffer 0x" + r1.ToString("X8") + " alvo 0x" + r2.ToString("X8"));
        Apresentar mostrar = Metodo<Apresentar>(troca, 8);
        Limpar limpar = Metodo<Limpar>(ctx, 50);
        float[] cor = new float[] { 0, 0, 0, 1 };
        Stopwatch t = Stopwatch.StartNew();
        long n = 0; Mensagem m;
        while (IsWindow(j) && t.Elapsed.TotalSeconds < 3600)
        {
            while (PeekMessageW(out m, IntPtr.Zero, 0, 0, 1)) { TranslateMessage(ref m); DispatchMessageW(ref m); }
            double f = t.Elapsed.TotalSeconds;
            cor[0] = (float)(0.5 + 0.5 * Math.Sin(f)); cor[1] = (float)(0.5 + 0.5 * Math.Sin(f * 1.3 + 2)); cor[2] = (float)(0.5 + 0.5 * Math.Sin(f * 1.7 + 4));
            if (r2 >= 0) limpar(ctx, alvo, cor);
            int p = mostrar(troca, sincronia, 0);
            n++;
            if (n == 1 || n == 300) { Console.WriteLine("quadro " + n + " em " + f.ToString("F2") + " s: 0x" + p.ToString("X8")); Console.Out.Flush(); }
            if (p < 0) return 4;
        }
        return 0;
    }
}
