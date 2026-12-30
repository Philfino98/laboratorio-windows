using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Text;
using System.Threading;
using System.Xml;
using System.Xml.Linq;

namespace Arranque
{
    enum Quando { Manual, Inicio, Maxima }
    enum Tela { Janela, Cheia, Full, Fundo }
    enum Tipo { Arquivo, Loja }

    class Item
    {
        public string Id, Nome, Caminho, Parametros, Pasta, Atalho;
        public Tipo Tipo;
        public bool Admin;
        public Quando Quando;
        public Tela Tela;

        public Item()
        {
            Id = Guid.NewGuid().ToString("N").Substring(0, 8);
            Nome = Caminho = Parametros = Pasta = Atalho = "";
            Quando = Quando.Inicio;
        }

        public Item Copia() { return (Item)MemberwiseClone(); }

        public string Resumo
        {
            get
            {
                string a = Quando == Quando.Manual ? "Só abre quando você mandar" : "Abre sozinho ao entrar no Windows";
                if (Quando == Quando.Maxima) a += ", antes dos outros";
                string b = Admin ? ", como administrador" : "";
                string c = Tela == Tela.Janela ? ", em janela." : Tela == Tela.Cheia ? ", ocupando a tela com a barra do Windows visível." : Tela == Tela.Full ? ", na tela inteira e sem bordas." : ", escondido na setinha ao lado do relógio.";
                return a + b + c;
            }
        }
    }

    static class Lugar
    {
        public const string Nome = "Arranque";
        public const string Versao = "1.0.0";
        public static string Dados { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), Nome); } }
        public static string Programas { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), Nome); } }
        public static string Executavel { get { return Path.Combine(Programas, Nome + ".exe"); } }
        public static string Arquivo { get { return Path.Combine(Dados, "programas.xml"); } }
        public static string Registro { get { return Path.Combine(Dados, "registro.txt"); } }
        public static string Este { get { return System.Reflection.Assembly.GetExecutingAssembly().Location; } }
        public static bool Instalado { get { return File.Exists(Executavel); } }
        public static bool RodandoInstalado { get { return string.Equals(Este, Executavel, StringComparison.OrdinalIgnoreCase); } }
    }

    static class Diario
    {
        static readonly object trava = new object();

        public static void Anotar(string texto)
        {
            lock (trava)
            {
                try
                {
                    if (!Directory.Exists(Lugar.Dados)) return;
                    FileInfo f = new FileInfo(Lugar.Registro);
                    if (f.Exists && f.Length > 400000)
                    {
                        string[] l = File.ReadAllLines(Lugar.Registro, Encoding.UTF8);
                        File.WriteAllLines(Lugar.Registro, l.Skip(l.Length / 2), new UTF8Encoding(true));
                    }
                    File.AppendAllText(Lugar.Registro, DateTime.Now.ToString("dd/MM/yyyy HH:mm:ss.fff", CultureInfo.InvariantCulture) + "  " + texto + Environment.NewLine, new UTF8Encoding(true));
                }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }
    }

    static class Lista
    {
        static readonly object trava = new object();
        static List<Item> itens = new List<Item>();
        static bool lida;
        static DateTime quando;

        public static List<Item> Todos
        {
            get
            {
                lock (trava)
                {
                    if (!lida || Data() != quando) Ler();
                    return itens.Select(i => i.Copia()).ToList();
                }
            }
        }

        public static Item Achar(string id) { return Todos.FirstOrDefault(i => i.Id == id); }

        public static void Gravar(IEnumerable<Item> novos)
        {
            lock (trava)
            {
                itens = novos.Select(i => i.Copia()).ToList();
                lida = true;
                XElement raiz = new XElement("arranque", new XAttribute("versao", "1"));
                foreach (Item i in itens)
                {
                    raiz.Add(new XElement("programa",
                        new XAttribute("id", i.Id),
                        new XAttribute("nome", i.Nome),
                        new XAttribute("tipo", i.Tipo.ToString().ToLowerInvariant()),
                        new XAttribute("caminho", i.Caminho),
                        new XAttribute("parametros", i.Parametros),
                        new XAttribute("pasta", i.Pasta),
                        new XAttribute("admin", i.Admin ? "sim" : "nao"),
                        new XAttribute("abrir", i.Quando.ToString().ToLowerInvariant()),
                        new XAttribute("tela", i.Tela.ToString().ToLowerInvariant()),
                        new XAttribute("atalho", i.Atalho)));
                }
                Directory.CreateDirectory(Lugar.Dados);
                string novo = Lugar.Arquivo + ".novo";
                using (StreamWriter w = new StreamWriter(novo, false, new UTF8Encoding(true))) new XDocument(raiz).Save(w);
                if (File.Exists(Lugar.Arquivo)) File.Replace(novo, Lugar.Arquivo, Lugar.Arquivo + ".anterior", true);
                else File.Move(novo, Lugar.Arquivo);
                quando = Data();
            }
        }

        static DateTime Data()
        {
            try { return File.GetLastWriteTimeUtc(Lugar.Arquivo); }
            catch (IOException) { return DateTime.MinValue; }
        }

        static void Ler()
        {
            lida = true;
            quando = Data();
            itens = new List<Item>();
            foreach (string arquivo in new[] { Lugar.Arquivo, Lugar.Arquivo + ".anterior" })
            {
                if (!File.Exists(arquivo)) continue;
                try
                {
                    itens = LerDe(arquivo);
                    return;
                }
                catch (Exception e) { Diario.Anotar("Não consegui ler " + arquivo + ": " + e.Message); }
            }
        }

        public static List<Item> LerDe(string arquivo)
        {
            XmlReaderSettings s = new XmlReaderSettings();
            s.DtdProcessing = DtdProcessing.Prohibit;
            s.XmlResolver = null;
            s.MaxCharactersInDocument = 4000000;
            using (XmlReader r = XmlReader.Create(arquivo, s)) return Interpretar(XDocument.Load(r));
        }

        static List<Item> Interpretar(XDocument d)
        {
            List<Item> r = new List<Item>();
            if (d.Root == null) return r;
            foreach (XElement e in d.Root.Elements("programa"))
            {
                Item i = new Item();
                i.Id = Texto(e, "id", i.Id);
                i.Nome = Texto(e, "nome", "");
                i.Caminho = Texto(e, "caminho", "");
                i.Parametros = Texto(e, "parametros", "");
                i.Pasta = Texto(e, "pasta", "");
                i.Atalho = Texto(e, "atalho", "");
                i.Admin = Texto(e, "admin", "nao") == "sim";
                i.Tipo = Escolha(e, "tipo", Tipo.Arquivo);
                i.Quando = Escolha(e, "abrir", Quando.Manual);
                i.Tela = Escolha(e, "tela", Tela.Janela);
                if (i.Caminho.Length > 0 && r.All(x => x.Id != i.Id)) r.Add(i);
            }
            return r;
        }

        static string Texto(XElement e, string n, string padrao)
        {
            XAttribute a = e.Attribute(n);
            return a == null ? padrao : a.Value;
        }

        static T Escolha<T>(XElement e, string n, T padrao) where T : struct
        {
            T v;
            return Enum.TryParse(Texto(e, n, ""), true, out v) && Enum.IsDefined(typeof(T), v) ? v : padrao;
        }
    }

    static class Sessao
    {
        static int elevado = -1, tipo = -1;

        public static int Numero { get { return System.Diagnostics.Process.GetCurrentProcess().SessionId; } }

        public static bool Elevado
        {
            get
            {
                if (elevado < 0) elevado = new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator) ? 1 : 0;
                return elevado == 1;
            }
        }

        public static bool SemUac
        {
            get
            {
                if (tipo < 0) tipo = TipoDeToken(System.Diagnostics.Process.GetCurrentProcess().Handle);
                return tipo == 1;
            }
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct WTSINFO
        {
            public int Estado, Sessao, B1, B2, B3, B4, B5, B6;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
            public string Estacao;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 17)]
            public string Dominio;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 21)]
            public string Usuario;
            public long Conectou, Desconectou, Mexeu, Entrou, Agora;
        }

        [DllImport("wtsapi32.dll", CharSet = CharSet.Unicode)]
        static extern bool WTSQuerySessionInformationW(IntPtr s, int sessao, int classe, out IntPtr dados, out int n);
        [DllImport("wtsapi32.dll")]
        static extern void WTSFreeMemory(IntPtr p);

        public static double SegundosDesdeAEntrada()
        {
            IntPtr p;
            int n;
            try
            {
                if (!WTSQuerySessionInformationW(IntPtr.Zero, -1, 24, out p, out n)) return -1;
                WTSINFO i = (WTSINFO)Marshal.PtrToStructure(p, typeof(WTSINFO));
                WTSFreeMemory(p);
                return (DateTime.UtcNow - DateTime.FromFileTimeUtc(i.Entrou)).TotalSeconds;
            }
            catch (Exception) { return -1; }
        }

        public static int TipoDeToken(IntPtr processo)
        {
            IntPtr t;
            if (!Nativo.OpenProcessToken(processo, 8, out t)) return 0;
            try { return Numerico(t, 18); } finally { Nativo.CloseHandle(t); }
        }

        public static int Numerico(IntPtr token, int classe)
        {
            IntPtr p = Marshal.AllocHGlobal(4);
            int n;
            try { return Nativo.GetTokenInformation(token, classe, p, 4, out n) ? Marshal.ReadInt32(p) : 0; }
            finally { Marshal.FreeHGlobal(p); }
        }

        public static bool ProtecaoDeAdministrador
        {
            get
            {
                try
                {
                    object v = Microsoft.Win32.Registry.GetValue(@"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System", "TypeOfAdminApprovalMode", 0);
                    return v is int && (int)v == 2;
                }
                catch (Exception) { return false; }
            }
        }

        public static bool RodarElevado(string programa, string parametros, bool esperar)
        {
            System.Diagnostics.ProcessStartInfo i = new System.Diagnostics.ProcessStartInfo(programa, parametros);
            i.UseShellExecute = true;
            i.Verb = "runas";
            try
            {
                using (System.Diagnostics.Process p = System.Diagnostics.Process.Start(i))
                {
                    if (esperar && p != null) { p.WaitForExit(); return p.ExitCode == 0; }
                    return true;
                }
            }
            catch (System.ComponentModel.Win32Exception) { return false; }
        }
    }
}
