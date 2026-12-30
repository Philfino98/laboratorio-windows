using System;
using System.Linq;
using System.Runtime.InteropServices;
using System.Security;

namespace Arranque
{
    static class Tarefas
    {
        public const string Inicio = "Iniciar", Chamar = "Chamar";
        const string Pasta = @"\Arranque";
        const string Permissoes = "D:(A;;FA;;;SY)(A;;FA;;;BA)(A;;GRGX;;;IU)";

        static dynamic Servico()
        {
            dynamic s = Activator.CreateInstance(Type.GetTypeFromProgID("Schedule.Service", true));
            s.Connect();
            return s;
        }

        static dynamic Tarefa(string nome)
        {
            return Servico().GetFolder(Pasta).GetTask(nome);
        }

        static string Xml(bool aoEntrar, string parametros, bool ligada)
        {
            string gatilho = aoEntrar ? "<Triggers><LogonTrigger><Enabled>true</Enabled></LogonTrigger></Triggers>" : "<Triggers />";
            string texto = aoEntrar ? "Abre os programas escolhidos no Arranque assim que alguém entra no Windows." : "Chama o Arranque quando alguém abre a janela ou um atalho dele.";
            return "<?xml version=\"1.0\" encoding=\"UTF-16\"?>"
                + "<Task version=\"1.3\" xmlns=\"http://schemas.microsoft.com/windows/2004/02/mit/task\">"
                + "<RegistrationInfo><Author>Arranque</Author><Description>" + texto + "</Description></RegistrationInfo>"
                + gatilho
                + "<Principals><Principal id=\"Author\"><GroupId>S-1-5-32-544</GroupId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>"
                + "<Settings><MultipleInstancesPolicy>Parallel</MultipleInstancesPolicy>"
                + "<DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries><StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>"
                + "<AllowHardTerminate>false</AllowHardTerminate><StartWhenAvailable>false</StartWhenAvailable>"
                + "<RunOnlyIfNetworkAvailable>false</RunOnlyIfNetworkAvailable>"
                + "<IdleSettings><StopOnIdleEnd>false</StopOnIdleEnd><RestartOnIdle>false</RestartOnIdle></IdleSettings>"
                + "<AllowStartOnDemand>true</AllowStartOnDemand><Enabled>" + (ligada ? "true" : "false") + "</Enabled><Hidden>false</Hidden>"
                + "<RunOnlyIfIdle>false</RunOnlyIfIdle><WakeToRun>false</WakeToRun>"
                + "<ExecutionTimeLimit>PT0S</ExecutionTimeLimit><Priority>1</Priority></Settings>"
                + "<Actions Context=\"Author\"><Exec><Command>" + SecurityElement.Escape("\"" + Lugar.Executavel + "\"") + "</Command>"
                + "<Arguments>" + parametros + "</Arguments></Exec></Actions></Task>";
        }

        public static void Criar(bool ligada)
        {
            dynamic s = Servico();
            dynamic raiz = s.GetFolder("\\");
            dynamic pasta;
            try { pasta = s.GetFolder(Pasta); }
            catch (Exception) { pasta = raiz.CreateFolder(Pasta, null); }
            pasta.RegisterTask(Inicio, Xml(true, "/inicio", ligada), 6, null, null, 4, Permissoes);
            pasta.RegisterTask(Chamar, Xml(false, "/residente", true), 6, null, null, 4, Permissoes);
        }

        public static bool Existe
        {
            get
            {
                try { return Tarefa(Chamar) != null; }
                catch (Exception) { return false; }
            }
        }

        public static bool Ligada
        {
            get
            {
                try { return Tarefa(Inicio).Enabled; }
                catch (Exception) { return false; }
            }
        }

        public static void Ligar(bool sim)
        {
            dynamic t = Tarefa(Inicio);
            if (t.Enabled != sim) t.Enabled = sim;
        }

        public static void Ajustar()
        {
            bool precisa = Lista.Todos.Any(i => i.Quando != Quando.Manual);
            try
            {
                if (Existe) Ligar(precisa);
            }
            catch (Exception e) { Diario.Anotar("Tarefa do Windows: " + e.Message); }
        }

        public static bool RodarChamar()
        {
            try
            {
                dynamic t = Tarefa(Chamar);
                try { t.RunEx(null, 4, Sessao.Numero, null); }
                catch (Exception) { t.Run(null); }
                return true;
            }
            catch (Exception e)
            {
                Diario.Anotar("Não consegui chamar o Arranque: " + e.Message);
                return false;
            }
        }

        public static void Apagar()
        {
            try
            {
                dynamic s = Servico();
                dynamic pasta = s.GetFolder(Pasta);
                foreach (string n in new[] { Inicio, Chamar })
                {
                    try { pasta.DeleteTask(n, 0); }
                    catch (Exception) { }
                }
                s.GetFolder("\\").DeleteFolder(Pasta, 0);
            }
            catch (Exception) { }
        }
    }
}
