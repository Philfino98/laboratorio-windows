using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32;

namespace Arranque
{
    class Alvo
    {
        public string Exe = "", Parametros = "", Pasta = "", Icone = "", Erro = "", Documento = "", Titulo;
        public bool Preta;

        static readonly string[] navegadores = { "chrome", "msedge", "firefox", "brave", "opera", "vivaldi", "chromium", "iexplore", "librewolf", "waterfox", "tor" };
        static readonly string[] libre = { "soffice", "scalc", "swriter", "simpress", "sdraw", "sbase", "smath", "sweb" };
        static readonly string[] varias = { "excel", "winword", "powerpnt", "outlook", "msaccess", "onenote", "visio", "mspub", "soffice.bin", "explorer" };

        public static bool Navegador(string exe) { return navegadores.Contains(Path.GetFileNameWithoutExtension(exe).ToLowerInvariant()); }

        public static bool VariasJanelas(string exe)
        {
            string n = Path.GetFileNameWithoutExtension(exe).ToLowerInvariant();
            return Navegador(exe) || varias.Contains(n) || libre.Contains(n);
        }

        public static string QuemTemAJanela(string exe)
        {
            if (exe.Length == 0) return exe;
            string n = Path.GetFileName(exe).ToLowerInvariant();
            if (n.EndsWith("_proxy.exe", StringComparison.Ordinal)) return Path.Combine(Path.GetDirectoryName(exe), n.Replace("_proxy.exe", ".exe"));
            string bin = libre.Contains(Path.GetFileNameWithoutExtension(n)) ? Path.Combine(Path.GetDirectoryName(exe), "soffice.bin") : "";
            return bin.Length > 0 && File.Exists(bin) ? bin : exe;
        }

        static string DocumentoEm(string parametros)
        {
            string achado = "";
            foreach (System.Text.RegularExpressions.Match m in System.Text.RegularExpressions.Regex.Matches(parametros, "\"([^\"]+\\.\\w{1,6})\"|(\\S+\\.\\w{1,6})"))
            {
                string p = m.Groups[1].Success ? m.Groups[1].Value : m.Groups[2].Value;
                try { if (File.Exists(Environment.ExpandEnvironmentVariables(p))) achado = Path.GetFileNameWithoutExtension(p); }
                catch (ArgumentException) { }
            }
            return achado;
        }

        public static Alvo Resolver(Item i)
        {
            Alvo a = new Alvo();
            string c = Environment.ExpandEnvironmentVariables(i.Caminho);
            a.Icone = c;
            a.Pasta = Environment.ExpandEnvironmentVariables(i.Pasta);
            string ext = Path.GetExtension(c).ToLowerInvariant();
            if (ext == ".lnk")
            {
                DadosDoAtalho d = Atalhos.Ler(c);
                if (d.Alvo.Length == 0) { a.Erro = "o atalho não aponta para um programa"; return a; }
                Item real = i.Copia();
                real.Caminho = d.Alvo;
                real.Parametros = Juntar(d.Parametros, i.Parametros);
                if (real.Pasta.Length == 0) real.Pasta = d.Pasta;
                return Resolver(real);
            }
            if (a.Pasta.Length == 0) a.Pasta = PastaDe(c);
            if (ext == ".exe" || ext == ".com" || ext == ".scr")
            {
                a.Exe = c;
                a.Parametros = i.Parametros;
                a.Preta = JanelaPreta(c);
                if (VariasJanelas(c) && !Navegador(c)) a.Documento = DocumentoEm(i.Parametros);
            }
            else if (ext == ".bat" || ext == ".cmd")
            {
                a.Exe = Path.Combine(Environment.SystemDirectory, "cmd.exe");
                a.Parametros = "/d /c \"" + Juntar("\"" + c + "\"", i.Parametros) + "\"";
                a.Preta = true;
            }
            else if (ext == ".appref-ms")
            {
                a.Exe = Path.Combine(Environment.SystemDirectory, "rundll32.exe");
                a.Parametros = "dfshim.dll,ShOpenVerbShortcut " + c + "|" + i.Parametros;
            }
            else if (ext == ".msc")
            {
                a.Exe = Path.Combine(Environment.SystemDirectory, "mmc.exe");
                a.Parametros = Juntar("\"" + c + "\"", i.Parametros);
            }
            else
            {
                a.Documento = Path.GetFileNameWithoutExtension(c);
                string comando = Nativo.Associacao(ext, 1);
                if (comando.Length == 0) { a.Erro = "nenhum programa abre arquivos " + ext; return a; }
                Separar(comando, a);
                a.Parametros = a.Parametros.Replace("/ou \"%u\"", "").Replace("%*", "");
                if (a.Parametros.IndexOf("%1", StringComparison.Ordinal) >= 0 || a.Parametros.IndexOf("%L", StringComparison.OrdinalIgnoreCase) >= 0) a.Parametros = a.Parametros.Replace("\"%1\"", "%1").Replace("%1", "\"" + c + "\"").Replace("\"%L\"", "\"" + c + "\"").Replace("\"%l\"", "\"" + c + "\"");
                else a.Parametros = Juntar(a.Parametros, "\"" + c + "\"");
                a.Parametros = Juntar(a.Parametros.Trim(), i.Parametros);
            }
            return a;
        }

        public static bool JanelaPreta(string exe)
        {
            try
            {
                using (FileStream f = new FileStream(exe, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                {
                    byte[] b = new byte[4];
                    f.Position = 0x3C;
                    if (f.Read(b, 0, 4) < 4) return false;
                    f.Position = BitConverter.ToInt32(b, 0) + 0x5C;
                    return f.Read(b, 0, 2) == 2 && BitConverter.ToUInt16(b, 0) == 3;
                }
            }
            catch (Exception) { return false; }
        }

        static void Separar(string comando, Alvo a)
        {
            comando = Environment.ExpandEnvironmentVariables(comando).Trim();
            if (comando.StartsWith("\"", StringComparison.Ordinal))
            {
                int f = comando.IndexOf('"', 1);
                if (f < 0) f = comando.Length;
                a.Exe = comando.Substring(1, f - 1);
                a.Parametros = f + 1 < comando.Length ? comando.Substring(f + 1).Trim() : "";
                return;
            }
            int p = comando.IndexOf(".exe", StringComparison.OrdinalIgnoreCase);
            p = p < 0 ? comando.IndexOf(' ') : p + 4;
            if (p < 0) p = comando.Length;
            a.Exe = comando.Substring(0, p);
            a.Parametros = comando.Substring(p).Trim();
            if (!Path.IsPathRooted(a.Exe)) a.Exe = Path.Combine(Environment.SystemDirectory, a.Exe);
        }

        static string PastaDe(string c)
        {
            try { return Path.GetDirectoryName(c) ?? ""; }
            catch (ArgumentException) { return ""; }
        }

        static string Juntar(string a, string b)
        {
            return (a + " " + b).Trim();
        }

        public static bool PastaAberta(string arquivo)
        {
            try
            {
                foreach (string alvo in new[] { arquivo, Path.GetDirectoryName(arquivo) })
                {
                    if (alvo == null) continue;
                    System.Security.AccessControl.FileSystemSecurity s = Directory.Exists(alvo) ? (System.Security.AccessControl.FileSystemSecurity)Directory.GetAccessControl(alvo) : File.GetAccessControl(alvo);
                    string eu = System.Security.Principal.WindowsIdentity.GetCurrent().User.Value;
                    foreach (System.Security.AccessControl.FileSystemAccessRule r in s.GetAccessRules(true, true, typeof(System.Security.Principal.SecurityIdentifier)))
                    {
                        string quem = r.IdentityReference.Value;
                        if (r.AccessControlType != System.Security.AccessControl.AccessControlType.Allow || (r.PropagationFlags & System.Security.AccessControl.PropagationFlags.InheritOnly) != 0) continue;
                        if (quem != eu && quem != "S-1-5-32-545" && quem != "S-1-5-11" && quem != "S-1-1-0" && quem != "S-1-5-4") continue;
                        if ((r.FileSystemRights & (System.Security.AccessControl.FileSystemRights.WriteData | System.Security.AccessControl.FileSystemRights.Delete | System.Security.AccessControl.FileSystemRights.DeleteSubdirectoriesAndFiles | System.Security.AccessControl.FileSystemRights.ChangePermissions | System.Security.AccessControl.FileSystemRights.TakeOwnership)) != 0) return true;
                    }
                }
            }
            catch (Exception) { }
            return false;
        }
    }

    class Aberto
    {
        public int Pid;
        public IntPtr Processo;
        public string Exe = "", Identidade = "", Erro = "";
        public bool ComoAdmin, Preta;
        public string Documento = "";
    }

    static class Abridor
    {
        public static Aberto Abrir(Item i, uint prioridade)
        {
            Aberto r = new Aberto();
            if (i.Tipo == Tipo.Loja) return AbrirDaLoja(i, r);
            Alvo a = Alvo.Resolver(i);
            r.Exe = a.Exe;
            r.Documento = a.Documento;
            if (a.Erro.Length > 0) { r.Erro = a.Erro; return r; }
            if (!File.Exists(a.Exe)) Unidades.Garantir();
            if (!File.Exists(a.Exe)) { r.Erro = "não achei " + a.Exe; return r; }
            string arquivo = Environment.ExpandEnvironmentVariables(i.Caminho);
            if (!File.Exists(arquivo)) Unidades.Garantir();
            if (!File.Exists(arquivo)) { r.Erro = "não achei " + arquivo; return r; }
            string pasta = Directory.Exists(a.Pasta) ? a.Pasta : Path.GetDirectoryName(a.Exe);
            short mostrar = (short)(i.Tela == Tela.Cheia ? Nativo.SW_SHOWMAXIMIZED : i.Tela == Tela.Fundo ? a.Preta ? Nativo.SW_HIDE : Nativo.SW_SHOWMINNOACTIVE : Nativo.SW_SHOWNORMAL);
            r.Preta = a.Preta;
            if (a.Preta) a.Titulo = i.Nome;
            string janela = Path.Combine(Environment.SystemDirectory, "conhost.exe");
            if (a.Preta && i.Tela != Tela.Fundo && File.Exists(janela))
            {
                a.Parametros = ("\"" + a.Exe + "\" " + a.Parametros).Trim();
                a.Exe = janela;
            }
            r.ComoAdmin = i.Admin || Sessao.SemUac;
            int erro;
            if (r.ComoAdmin && !Sessao.Elevado) return PelaPergunta(a, pasta, mostrar, r);
            if (r.ComoAdmin || !Sessao.Elevado) erro = Direto(a, pasta, mostrar, prioridade, r);
            else
            {
                erro = Comum(a, pasta, mostrar, prioridade, r);
                if (erro == 740)
                {
                    r.ComoAdmin = true;
                    erro = Direto(a, pasta, mostrar, prioridade, r);
                }
                else if (erro != 0 && PelaAreaDeTrabalho(a, pasta, mostrar)) erro = 0;
            }
            if (erro != 0) r.Erro = new Win32Exception(erro).Message;
            return r;
        }

        static StringBuilder Linha(Alvo a)
        {
            return new StringBuilder(("\"" + a.Exe + "\" " + a.Parametros).Trim(), 32768);
        }

        static Nativo.STARTUPINFO Partida(short mostrar, string titulo)
        {
            Nativo.STARTUPINFO s = new Nativo.STARTUPINFO();
            s.lpTitle = titulo;
            s.cb = Marshal.SizeOf(typeof(Nativo.STARTUPINFO));
            s.dwFlags = 1;
            s.wShowWindow = mostrar;
            return s;
        }

        static int Direto(Alvo a, string pasta, short mostrar, uint prioridade, Aberto r)
        {
            Nativo.STARTUPINFO s = Partida(mostrar, a.Titulo);
            Nativo.PROCESS_INFORMATION p;
            if (!Nativo.CreateProcessW(a.Exe, Linha(a), IntPtr.Zero, IntPtr.Zero, false, prioridade | Nativo.CREATE_NEW_CONSOLE, IntPtr.Zero, pasta, ref s, out p)) return Marshal.GetLastWin32Error();
            Nativo.CloseHandle(p.hThread);
            r.Pid = p.dwProcessId;
            r.Processo = p.hProcess;
            return 0;
        }

        static int Comum(Alvo a, string pasta, short mostrar, uint prioridade, Aberto r)
        {
            IntPtr t = TokenComum();
            if (t == IntPtr.Zero) return 1312;
            IntPtr env = IntPtr.Zero;
            try
            {
                if (!Nativo.CreateEnvironmentBlock(out env, t, false)) env = IntPtr.Zero;
                Nativo.STARTUPINFO s = Partida(mostrar, a.Titulo);
                s.lpDesktop = "winsta0\\default";
                Nativo.PROCESS_INFORMATION p;
                if (!Nativo.CreateProcessWithTokenW(t, 0, a.Exe, Linha(a), prioridade | Nativo.CREATE_NEW_CONSOLE | (env == IntPtr.Zero ? 0 : Nativo.CREATE_UNICODE_ENVIRONMENT), env, pasta, ref s, out p)) return Marshal.GetLastWin32Error();
                Nativo.CloseHandle(p.hThread);
                r.Pid = p.dwProcessId;
                r.Processo = p.hProcess;
                return 0;
            }
            finally
            {
                if (env != IntPtr.Zero) Nativo.DestroyEnvironmentBlock(env);
                Nativo.CloseHandle(t);
            }
        }

        public static IntPtr TokenComum()
        {
            for (int vez = 0; vez < 60; vez++)
            {
                foreach (string nome in new[] { "explorer", "sihost", "taskhostw", "RuntimeBroker" })
                {
                    foreach (Process p in Process.GetProcessesByName(nome))
                    {
                        using (p)
                        {
                            int sessao;
                            if (!Nativo.ProcessIdToSessionId(p.Id, out sessao) || sessao != Sessao.Numero) continue;
                            IntPtr h = Nativo.OpenProcess(Nativo.PROCESS_QUERY_LIMITED_INFORMATION, false, p.Id), t, novo;
                            if (h == IntPtr.Zero) continue;
                            try
                            {
                                if (!Nativo.OpenProcessToken(h, 0x2 | 0x1 | 0x8, out t)) continue;
                                try
                                {
                                    if (Sessao.Numerico(t, 18) != 3 || Sessao.Numerico(t, 29) != 0) continue;
                                    if (Nativo.DuplicateTokenEx(t, 0x2 | 0x1 | 0x8 | 0x80 | 0x100, IntPtr.Zero, 2, 1, out novo)) return novo;
                                }
                                finally { Nativo.CloseHandle(t); }
                            }
                            finally { Nativo.CloseHandle(h); }
                        }
                    }
                }
                System.Threading.Thread.Sleep(250);
            }
            return IntPtr.Zero;
        }

        static bool PelaAreaDeTrabalho(Alvo a, string pasta, short mostrar)
        {
            try
            {
                dynamic janelas = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application", true));
                dynamic mesa = janelas.Windows().FindWindowSW(0, 0, 8, 0, 1);
                mesa.Document.Application.ShellExecute(a.Exe, a.Parametros, pasta, "open", (int)mostrar);
                return true;
            }
            catch (Exception e)
            {
                Diario.Anotar("Pela área de trabalho: " + e.Message);
                return false;
            }
        }

        static Aberto PelaPergunta(Alvo a, string pasta, short mostrar, Aberto r)
        {
            Nativo.SHELLEXECUTEINFO s = new Nativo.SHELLEXECUTEINFO();
            s.cbSize = Marshal.SizeOf(typeof(Nativo.SHELLEXECUTEINFO));
            s.fMask = 0x40 | 0x400;
            s.lpVerb = "runas";
            s.lpFile = a.Exe;
            s.lpParameters = a.Parametros;
            s.lpDirectory = pasta;
            s.nShow = mostrar;
            if (!Nativo.ShellExecuteExW(ref s))
            {
                int e = Marshal.GetLastWin32Error();
                r.Erro = e == 1223 ? "a autorização foi negada" : new Win32Exception(e).Message;
                return r;
            }
            r.Processo = s.hProcess;
            if (s.hProcess != IntPtr.Zero) r.Pid = PidDe(s.hProcess);
            return r;
        }

        [DllImport("kernel32.dll")]
        static extern int GetProcessId(IntPtr h);

        static int PidDe(IntPtr h) { return GetProcessId(h); }

        static Aberto AbrirDaLoja(Item i, Aberto r)
        {
            r.Identidade = i.Caminho;
            Alvo a = new Alvo();
            a.Exe = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe");
            a.Parametros = "shell:AppsFolder\\" + i.Caminho;
            Aberto e = new Aberto();
            int erro = Sessao.Elevado && !Sessao.SemUac ? Comum(a, Path.GetDirectoryName(a.Exe), 1, Nativo.NORMAL_PRIORITY_CLASS, e) : Direto(a, Path.GetDirectoryName(a.Exe), 1, Nativo.NORMAL_PRIORITY_CLASS, e);
            if (e.Processo != IntPtr.Zero) Nativo.CloseHandle(e.Processo);
            if (erro != 0) r.Erro = new Win32Exception(erro).Message;
            return r;
        }
    }

    static class Unidades
    {
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern int QueryDosDeviceW(string nome, StringBuilder alvo, int n);

        static readonly object trava = new object();
        static string ultimo = "";

        public static void Garantir()
        {
            lock (trava)
            {
                try
                {
                    foreach (KeyValuePair<string, string> u in Conhecidas())
                    {
                        if (Directory.Exists(u.Key + ":\\")) continue;
                        Nativo.NETRESOURCE r = new Nativo.NETRESOURCE();
                        r.dwType = 1;
                        r.lpLocalName = u.Key + ":";
                        r.lpRemoteName = u.Value;
                        int e = Nativo.WNetAddConnection2W(ref r, null, null, 4);
                        Contar("Unidade " + u.Key + ": (" + u.Value + "): " + (e == 0 ? "ligada" : new Win32Exception(e).Message));
                    }
                }
                catch (Exception e) { Contar("Unidades de rede: " + e.Message); }
            }
        }

        static void Contar(string texto)
        {
            if (texto != ultimo) Diario.Anotar(texto);
            ultimo = texto;
        }

        static Dictionary<string, string> Conhecidas()
        {
            Dictionary<string, string> l = new Dictionary<string, string>();
            using (RegistryKey rede = Registry.CurrentUser.OpenSubKey("Network"))
            {
                foreach (string letra in rede == null ? new string[0] : rede.GetSubKeyNames())
                {
                    using (RegistryKey k = rede.OpenSubKey(letra))
                    {
                        string remoto = k == null ? null : k.GetValue("RemotePath") as string;
                        if (letra.Length == 1 && !string.IsNullOrEmpty(remoto)) l[letra.ToUpperInvariant()] = remoto;
                    }
                }
            }
            if (!Sessao.Elevado || Sessao.SemUac) return l;
            IntPtr t = Abridor.TokenComum();
            if (t == IntPtr.Zero) return l;
            try
            {
                using (System.Security.Principal.WindowsIdentity.Impersonate(t))
                {
                    for (char c = 'A'; c <= 'Z'; c++)
                    {
                        StringBuilder s = new StringBuilder(1024);
                        if (QueryDosDeviceW(c + ":", s, s.Capacity) == 0) continue;
                        System.Text.RegularExpressions.Match m = System.Text.RegularExpressions.Regex.Match(s.ToString(), @"^\\Device\\[^\\]+\\;[^\\]+\\(.+)$");
                        if (m.Success) l[c.ToString()] = @"\\" + m.Groups[1].Value;
                    }
                }
            }
            finally { Nativo.CloseHandle(t); }
            return l;
        }
    }
}
