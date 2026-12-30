using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace Arranque
{
    static class Icones
    {
        static readonly Dictionary<string, Bitmap> guardados = new Dictionary<string, Bitmap>();
        static Icon programa;

        public static Icon Programa
        {
            get
            {
                if (programa == null)
                {
                    using (Stream s = typeof(Icones).Assembly.GetManifestResourceStream("arranque.ico")) programa = new Icon(s);
                }
                return programa;
            }
        }

        public static Bitmap De(Item i, int lado)
        {
            string chave = (i.Tipo == Tipo.Loja ? "shell:AppsFolder\\" : "") + i.Caminho;
            string k = chave + "|" + lado;
            lock (guardados)
            {
                Bitmap b;
                if (guardados.TryGetValue(k, out b)) return b;
            }
            Bitmap n = PelaCasca(chave, lado) ?? PeloArquivo(i.Caminho, lado);
            lock (guardados) guardados[k] = n;
            return n;
        }

        static Bitmap PelaCasca(string caminho, int lado)
        {
            try
            {
                Guid iid = typeof(Nativo.IShellItemImageFactory).GUID;
                object o;
                if (Nativo.SHCreateItemFromParsingName(caminho, IntPtr.Zero, ref iid, out o) != 0 || o == null) return null;
                IntPtr h;
                int e = ((Nativo.IShellItemImageFactory)o).GetImage(new Nativo.SIZE(lado, lado), 4, out h);
                Marshal.ReleaseComObject(o);
                if (e != 0 || h == IntPtr.Zero) return null;
                try { return ComTransparencia(h); } finally { Nativo.DeleteObject(h); }
            }
            catch (Exception) { return null; }
        }

        static Bitmap ComTransparencia(IntPtr h)
        {
            using (Bitmap b = Image.FromHbitmap(h))
            {
                if (Image.GetPixelFormatSize(b.PixelFormat) < 32) return new Bitmap(b);
                Rectangle r = new Rectangle(0, 0, b.Width, b.Height);
                BitmapData d = b.LockBits(r, ImageLockMode.ReadOnly, b.PixelFormat);
                try
                {
                    byte[] linha = new byte[d.Width * 4];
                    bool vazio = true;
                    for (int y = 0; y < d.Height && vazio; y++)
                    {
                        Marshal.Copy(new IntPtr(d.Scan0.ToInt64() + (long)y * d.Stride), linha, 0, linha.Length);
                        for (int i = 3; i < linha.Length && vazio; i += 4) vazio = linha[i] == 0;
                    }
                    if (vazio) return null;
                    using (Bitmap a = new Bitmap(b.Width, b.Height, d.Stride, PixelFormat.Format32bppPArgb, d.Scan0)) return new Bitmap(a);
                }
                finally { b.UnlockBits(d); }
            }
        }

        static Bitmap PeloArquivo(string caminho, int lado)
        {
            try
            {
                Nativo.SHFILEINFO f = new Nativo.SHFILEINFO();
                if (Nativo.SHGetFileInfoW(caminho, 0x80, ref f, Marshal.SizeOf(typeof(Nativo.SHFILEINFO)), 0x100 | (uint)(File.Exists(caminho) ? 0 : 0x10)) != IntPtr.Zero && f.hIcon != IntPtr.Zero)
                {
                    try { using (Icon i = Icon.FromHandle(f.hIcon)) return i.ToBitmap(); }
                    finally { Nativo.DestroyIcon(f.hIcon); }
                }
            }
            catch (Exception) { }
            return SystemIcons.Application.ToBitmap();
        }
    }

    class Oferta
    {
        public string Nome, Caminho, Parametros = "", Detalhe = "";
        public Tipo Tipo;
        public Bitmap Icone;

        public Item Virar()
        {
            Item i = new Item();
            i.Nome = Nome;
            i.Caminho = Caminho;
            i.Parametros = Parametros;
            i.Tipo = Tipo;
            i.Pasta = Tipo == Tipo.Arquivo ? Path.GetDirectoryName(Caminho) : "";
            return i;
        }
    }

    static class Catalogo
    {
        static readonly string[] fora = { "uninstall", "desinstalar", "remover ", "readme", "leia-me", "leiame", "release notes", "manual", "help", "ajuda", "website", "documentation", "documentação" };

        public static List<Oferta> Programas()
        {
            List<Oferta> l = new List<Oferta>();
            try
            {
                dynamic casca = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application", true));
                dynamic pasta = casca.NameSpace("shell:AppsFolder");
                foreach (dynamic x in pasta.Items())
                {
                    Oferta o = new Oferta();
                    o.Nome = (string)x.Name;
                    string id = (string)x.Path;
                    string alvo = x.ExtendedProperty("System.Link.TargetParsingPath") as string;
                    if (!string.IsNullOrEmpty(alvo) && File.Exists(alvo))
                    {
                        o.Caminho = alvo;
                        o.Parametros = x.ExtendedProperty("System.Link.Arguments") as string ?? "";
                        o.Detalhe = alvo;
                    }
                    else if (id.IndexOf('!') > 0)
                    {
                        o.Tipo = Tipo.Loja;
                        o.Caminho = id;
                        o.Detalhe = "Aplicativo da Loja";
                    }
                    else continue;
                    l.Add(o);
                }
            }
            catch (Exception e)
            {
                Diario.Anotar("Lista do menu Iniciar: " + e.Message);
                l.Clear();
            }
            if (l.Count == 0) DosAtalhos(l);
            return l.Where(o => o.Nome.Length > 0 && !(o.Tipo == Tipo.Arquivo && fora.Any(f => o.Nome.ToLowerInvariant().Contains(f))) && Serve(o)).GroupBy(o => o.Nome + "|" + o.Caminho + "|" + o.Parametros).Select(g => g.First()).OrderBy(o => o.Nome, StringComparer.CurrentCultureIgnoreCase).ToList();
        }

        static bool Serve(Oferta o)
        {
            if (o.Tipo == Tipo.Loja) return true;
            if (string.Equals(o.Caminho, Lugar.Executavel, StringComparison.OrdinalIgnoreCase)) return false;
            string e = Path.GetExtension(o.Caminho).ToLowerInvariant();
            return e == ".exe" || e == ".bat" || e == ".cmd" || e == ".msc" || e == ".com";
        }

        static void DosAtalhos(List<Oferta> l)
        {
            foreach (Environment.SpecialFolder p in new[] { Environment.SpecialFolder.CommonPrograms, Environment.SpecialFolder.Programs })
            {
                string raiz = Environment.GetFolderPath(p);
                if (!Directory.Exists(raiz)) continue;
                string[] arquivos;
                try { arquivos = Directory.GetFiles(raiz, "*.lnk", SearchOption.AllDirectories); }
                catch (Exception) { continue; }
                foreach (string f in arquivos)
                {
                    DadosDoAtalho d = Atalhos.Ler(f);
                    if (d.Alvo.Length == 0 || !File.Exists(d.Alvo)) continue;
                    Oferta o = new Oferta();
                    o.Nome = Path.GetFileNameWithoutExtension(f);
                    o.Caminho = d.Alvo;
                    o.Parametros = d.Parametros;
                    o.Detalhe = d.Alvo;
                    l.Add(o);
                }
            }
        }

        public static List<Oferta> Navegadores()
        {
            List<Oferta> l = new List<Oferta>();
            foreach (RegistryKey raiz in new[] { Registry.LocalMachine, Registry.CurrentUser })
            {
                using (RegistryKey k = raiz.OpenSubKey(@"SOFTWARE\Clients\StartMenuInternet"))
                {
                    if (k == null) continue;
                    foreach (string n in k.GetSubKeyNames())
                    {
                        using (RegistryKey c = k.OpenSubKey(n + @"\shell\open\command"), t = k.OpenSubKey(n))
                        {
                            string caminho = c == null ? null : c.GetValue("") as string;
                            if (string.IsNullOrEmpty(caminho)) continue;
                            caminho = caminho.Trim().Trim('"');
                            int f = caminho.IndexOf(".exe", StringComparison.OrdinalIgnoreCase);
                            if (f > 0) caminho = caminho.Substring(0, f + 4);
                            if (!File.Exists(caminho) || !Alvo.Navegador(caminho) || l.Any(o => string.Equals(o.Caminho, caminho, StringComparison.OrdinalIgnoreCase))) continue;
                            if (Path.GetFileName(caminho).Equals("iexplore.exe", StringComparison.OrdinalIgnoreCase)) continue;
                            Oferta b = new Oferta();
                            b.Nome = t == null ? n : (t.GetValue("") as string ?? n);
                            b.Caminho = caminho;
                            l.Add(b);
                        }
                    }
                }
            }
            string padrao = Padrao();
            return l.OrderBy(o => string.Equals(o.Caminho, padrao, StringComparison.OrdinalIgnoreCase) ? 0 : 1).ThenBy(o => o.Nome).ToList();
        }

        static string Padrao()
        {
            try
            {
                string id = Registry.GetValue(@"HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice", "ProgId", null) as string;
                string c = id == null ? null : Registry.GetValue(@"HKEY_CLASSES_ROOT\" + id + @"\shell\open\command", "", null) as string;
                if (c == null) return "";
                c = c.Trim().TrimStart('"');
                int f = c.IndexOf(".exe", StringComparison.OrdinalIgnoreCase);
                return f > 0 ? c.Substring(0, f + 4) : "";
            }
            catch (Exception) { return ""; }
        }
    }
}
