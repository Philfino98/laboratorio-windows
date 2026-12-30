using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Text;

namespace Arranque
{
    class DadosDoAtalho
    {
        public string Alvo = "", Parametros = "", Pasta = "", Icone = "";
    }

    static class Atalhos
    {
        [ComImport, Guid("00021401-0000-0000-C000-000000000046")]
        class Vinculo { }

        [ComImport, Guid("000214F9-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IShellLinkW
        {
            void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n, IntPtr fd, uint f);
            void GetIDList(out IntPtr l);
            void SetIDList(IntPtr l);
            void GetDescription([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n);
            void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string s);
            void GetWorkingDirectory([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n);
            void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string s);
            void GetArguments([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n);
            void SetArguments([MarshalAs(UnmanagedType.LPWStr)] string s);
            void GetHotkey(out short k);
            void SetHotkey(short k);
            void GetShowCmd(out int c);
            void SetShowCmd(int c);
            void GetIconLocation([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n, out int i);
            void SetIconLocation([MarshalAs(UnmanagedType.LPWStr)] string s, int i);
            void SetRelativePath([MarshalAs(UnmanagedType.LPWStr)] string s, uint r);
            void Resolve(IntPtr h, uint f);
            void SetPath([MarshalAs(UnmanagedType.LPWStr)] string s);
        }

        public static DadosDoAtalho Ler(string arquivo)
        {
            DadosDoAtalho d = new DadosDoAtalho();
            object o = new Vinculo();
            try
            {
                ((IPersistFile)o).Load(arquivo, 0);
                IShellLinkW l = (IShellLinkW)o;
                StringBuilder s = new StringBuilder(1024);
                l.GetPath(s, s.Capacity, IntPtr.Zero, 4);
                d.Alvo = Environment.ExpandEnvironmentVariables(s.ToString());
                s = new StringBuilder(2048);
                l.GetArguments(s, s.Capacity);
                d.Parametros = s.ToString();
                s = new StringBuilder(1024);
                l.GetWorkingDirectory(s, s.Capacity);
                d.Pasta = Environment.ExpandEnvironmentVariables(s.ToString());
                string real = Nativo.AlvoDoInstalador(arquivo);
                if (real.Length > 0) d.Alvo = real;
            }
            catch (Exception e) { Diario.Anotar("Atalho " + arquivo + ": " + e.Message); }
            finally { Marshal.ReleaseComObject(o); }
            return d;
        }

        public static void Criar(string arquivo, string alvo, string parametros, string icone, int indice, string descricao)
        {
            object o = new Vinculo();
            try
            {
                IShellLinkW l = (IShellLinkW)o;
                l.SetPath(alvo);
                l.SetArguments(parametros);
                l.SetWorkingDirectory(Path.GetDirectoryName(alvo));
                l.SetDescription(descricao);
                l.SetIconLocation(icone, indice);
                ((IPersistFile)o).Save(arquivo, true);
            }
            finally { Marshal.ReleaseComObject(o); }
        }

        public static bool Nosso(string arquivo, string id)
        {
            if (!arquivo.EndsWith(".lnk", StringComparison.OrdinalIgnoreCase) || !File.Exists(arquivo)) return false;
            DadosDoAtalho d = Ler(arquivo);
            return string.Equals(d.Alvo, Lugar.Executavel, StringComparison.OrdinalIgnoreCase) && string.Equals(d.Parametros.Trim(), "/abrir " + id, StringComparison.OrdinalIgnoreCase);
        }

        public static string NomeLivre(string pasta, string nome)
        {
            foreach (char c in Path.GetInvalidFileNameChars()) nome = nome.Replace(c, ' ');
            nome = nome.Trim();
            if (nome.Length == 0) nome = "Programa";
            string p = Path.Combine(pasta, nome + ".lnk");
            for (int i = 2; File.Exists(p); i++) p = Path.Combine(pasta, nome + " (" + i + ").lnk");
            return p;
        }
    }
}
