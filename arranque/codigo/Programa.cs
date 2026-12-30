using System;
using System.Linq;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("Arranque")]
[assembly: AssemblyProduct("Arranque")]
[assembly: AssemblyDescription("Abre os programas da empresa junto com o Windows")]
[assembly: AssemblyCompany("Gonello")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]
[assembly: System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.8", FrameworkDisplayName = ".NET Framework 4.8")]

namespace Arranque
{
    static class Programa
    {
        [STAThread]
        static int Main(string[] a)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
            string modo = a.Length > 0 ? a[0].ToLowerInvariant() : "";
            bool calado = a.Any(x => x.Equals("/silencioso", StringComparison.OrdinalIgnoreCase));
            try
            {
                switch (modo)
                {
                    case "/inicio": return Residir(true);
                    case "/residente": return Residir(false);
                    case "/abrir": return a.Length > 1 ? Pedir("abrir " + a[1]) : 2;
                    case "/instalar": return Instalar(calado, false, Valor(a, "/lista"));
                    case "/desinstalar": return Desinstalar(calado, a.Any(x => x.Equals("/apagar-lista", StringComparison.OrdinalIgnoreCase)));
                    case "/limpar": Instalador.Limpar(int.Parse(a[1])); return 0;
                    case "/estado": return Estado(a);
                }
                if (Lugar.RodandoInstalado) return Pedir("mostrar");
                return Instalar(false, true, "");
            }
            catch (Exception e)
            {
                Diario.Anotar("Erro: " + e);
                if (!calado && modo != "/inicio") Caixa.Dizer(null, "O Arranque encontrou um erro", e.Message);
                return 1;
            }
        }

        static string Valor(string[] a, string nome)
        {
            int i = Array.FindIndex(a, x => x.Equals(nome, StringComparison.OrdinalIgnoreCase));
            return i >= 0 && i + 1 < a.Length ? System.IO.Path.GetFullPath(a[i + 1]) : "";
        }

        static int Residir(bool noArranque)
        {
            bool novo;
            using (Mutex m = new Mutex(true, "Local\\Arranque.Residente", out novo))
            {
                if (!novo) return 0;
                Application.ThreadException += delegate (object s, ThreadExceptionEventArgs e) { Diario.Anotar("Erro na janela: " + e.Exception); };
                AppDomain.CurrentDomain.ProcessExit += delegate { Diario.Anotar("Processo do Arranque encerrado"); };
                AppDomain.CurrentDomain.UnhandledException += delegate (object s, UnhandledExceptionEventArgs e) { Diario.Anotar("Erro: " + e.ExceptionObject); };
                Application.Run(new Residente(noArranque));
                GC.KeepAlive(m);
            }
            return 0;
        }

        static int Pedir(string pedido)
        {
            string r = Canal.Pedir(pedido, 400);
            if (r == null)
            {
                if (!Tarefas.RodarChamar()) return Consertar();
                for (int i = 0; i < 40 && r == null; i++) r = Canal.Pedir(pedido, 500);
            }
            if (r == null) return Consertar();
            if (r.StartsWith("erro", StringComparison.Ordinal))
            {
                Caixa.Dizer(null, "O programa não abriu", r.Substring(4).Trim());
                return 1;
            }
            return 0;
        }

        static int Consertar()
        {
            string motivo = Sessao.ProtecaoDeAdministrador ? "A Proteção de administrador do Windows está ligada neste computador e não deixou o Arranque abrir sozinho." : "O Windows não deixou o Arranque abrir. Isso acontece quando a conta não é de administrador ou quando a tarefa dele foi apagada.";
            if (!Caixa.Perguntar(null, "O Arranque não respondeu", motivo + " Posso tentar de novo pedindo a sua autorização.", "Tentar de novo")) return 1;
            return Sessao.RodarElevado(Lugar.Executavel, "/instalar /silencioso", true) ? Pedir("mostrar") : 1;
        }

        static int Instalar(bool calado, bool perguntar, string lista)
        {
            if (!Sessao.Elevado)
            {
                if (perguntar && !JanelaInstalar.Instalar()) return 1;
                return Sessao.RodarElevado(Lugar.Este, "/instalar" + (calado ? " /silencioso" : "") + (lista.Length > 0 ? " /lista \"" + lista + "\"" : ""), true) ? 0 : 1;
            }
            if (perguntar && !JanelaInstalar.Instalar()) return 1;
            Instalador.Instalar(lista);
            if (calado) { Tarefas.RodarChamar(); return 0; }
            return Pedir("mostrar");
        }

        static int Desinstalar(bool calado, bool apagarLista)
        {
            if (!calado && !JanelaInstalar.Remover(out apagarLista)) return 1;
            if (!Sessao.Elevado) return Sessao.RodarElevado(Lugar.Este, "/desinstalar /silencioso" + (apagarLista ? " /apagar-lista" : ""), true) ? 0 : 1;
            Instalador.Remover(apagarLista);
            return 0;
        }

        static int Estado(string[] a)
        {
            string r = Canal.Pedir("estado", 1000) ?? "desligado";
            if (a.Length > 1) System.IO.File.WriteAllText(a[1], r);
            return 0;
        }
    }
}
