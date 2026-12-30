using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Threading;
using Microsoft.Win32;

namespace Arranque
{
    static class Instalador
    {
        const string ChaveRemover = @"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Arranque";

        static string AtalhoDoMenu { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonPrograms), "Arranque.lnk"); } }

        public static void Instalar(string lista)
        {
            List<Item> nova = lista.Length > 0 ? Lista.LerDe(lista) : null;
            FecharResidentes();
            Directory.CreateDirectory(Lugar.Programas);
            if (!Lugar.RodandoInstalado) Copiar(Lugar.Este, Lugar.Executavel);
            List<Item> soltos = SepararSuspeitos();
            ProtegerDados();
            if (nova != null) Lista.Gravar(nova);
            else if (soltos != null) Lista.Gravar(soltos);
            Tarefas.Criar(Lista.Todos.Any(i => i.Quando != Quando.Manual));
            Atalhos.Criar(AtalhoDoMenu, Lugar.Executavel, "", Lugar.Executavel, 0, "Escolher o que abre com o Windows");
            using (RegistryKey k = Registry.LocalMachine.CreateSubKey(ChaveRemover))
            {
                k.SetValue("DisplayName", "Arranque");
                k.SetValue("DisplayVersion", Lugar.Versao);
                k.SetValue("DisplayIcon", Lugar.Executavel);
                k.SetValue("InstallLocation", Lugar.Programas);
                k.SetValue("UninstallString", "\"" + Lugar.Executavel + "\" /desinstalar");
                k.SetValue("QuietUninstallString", "\"" + Lugar.Executavel + "\" /desinstalar /silencioso");
                k.SetValue("EstimatedSize", (int)(new FileInfo(Lugar.Executavel).Length / 1024), RegistryValueKind.DWord);
                k.SetValue("NoModify", 1, RegistryValueKind.DWord);
                k.SetValue("NoRepair", 1, RegistryValueKind.DWord);
            }
            RefazerAtalhos();
            Preparar("install");
            Diario.Anotar("Instalado, versão " + Lugar.Versao + ", com " + Lista.Todos.Count + " programa(s) na lista");
        }

        static void Preparar(string acao)
        {
            string ngen = Path.Combine(System.Runtime.InteropServices.RuntimeEnvironment.GetRuntimeDirectory(), "ngen.exe");
            if (!File.Exists(ngen)) return;
            try
            {
                ProcessStartInfo i = new ProcessStartInfo(ngen, acao + " \"" + Lugar.Executavel + "\" /silent /nologo");
                i.UseShellExecute = false;
                i.CreateNoWindow = true;
                using (Process p = Process.Start(i)) p.WaitForExit(60000);
            }
            catch (Exception e) { Diario.Anotar("Preparação do .NET: " + e.Message); }
        }

        static void RefazerAtalhos()
        {
            List<Item> l = Lista.Todos;
            bool mudou = false;
            foreach (Item i in l)
            {
                if (i.Atalho.Length == 0 || Atalhos.Nosso(i.Atalho, i.Id)) continue;
                try { i.Atalho = CriarAtalho(i); mudou = true; }
                catch (Exception e) { Diario.Anotar("Atalho de " + i.Nome + ": " + e.Message); }
            }
            if (mudou) Lista.Gravar(l);
        }

        static void Copiar(string de, string para)
        {
            for (int i = 0; ; i++)
            {
                try
                {
                    File.WriteAllBytes(para, File.ReadAllBytes(de));
                    return;
                }
                catch (IOException)
                {
                    if (i >= 20) throw;
                    Thread.Sleep(300);
                }
            }
        }

        public static bool DadosConfiaveis
        {
            get
            {
                try
                {
                    if ((File.GetAttributes(Lugar.Dados) & FileAttributes.ReparsePoint) != 0) return false;
                    DirectorySecurity d = Directory.GetAccessControl(Lugar.Dados);
                    if (!DeAdministrador(d)) return false;
                    return d.AreAccessRulesProtected || !File.Exists(Lugar.Arquivo) || DeAdministrador(File.GetAccessControl(Lugar.Arquivo));
                }
                catch (Exception) { return false; }
            }
        }

        static bool DeAdministrador(FileSystemSecurity s)
        {
            SecurityIdentifier dono = (SecurityIdentifier)s.GetOwner(typeof(SecurityIdentifier));
            return dono.IsWellKnown(WellKnownSidType.BuiltinAdministratorsSid) || dono.IsWellKnown(WellKnownSidType.LocalSystemSid);
        }

        static List<Item> SepararSuspeitos()
        {
            if (!Directory.Exists(Lugar.Dados) || DadosConfiaveis) return null;
            List<Item> l = new List<Item>();
            try { if (File.Exists(Lugar.Arquivo)) l = Lista.LerDe(Lugar.Arquivo); }
            catch (Exception) { }
            foreach (Item i in l) i.Admin = false;
            Directory.Move(Lugar.Dados, Lugar.Dados + ".antes-" + DateTime.Now.ToString("yyyyMMddHHmmss"));
            return l;
        }

        static void ProtegerDados()
        {
            Directory.CreateDirectory(Lugar.Dados);
            SecurityIdentifier adm = new SecurityIdentifier(WellKnownSidType.BuiltinAdministratorsSid, null), sis = new SecurityIdentifier(WellKnownSidType.LocalSystemSid, null), usu = new SecurityIdentifier(WellKnownSidType.BuiltinUsersSid, null);
            DirectorySecurity s = new DirectorySecurity();
            s.SetOwner(adm);
            s.SetAccessRuleProtection(true, false);
            InheritanceFlags h = InheritanceFlags.ContainerInherit | InheritanceFlags.ObjectInherit;
            s.AddAccessRule(new FileSystemAccessRule(sis, FileSystemRights.FullControl, h, PropagationFlags.None, AccessControlType.Allow));
            s.AddAccessRule(new FileSystemAccessRule(adm, FileSystemRights.FullControl, h, PropagationFlags.None, AccessControlType.Allow));
            s.AddAccessRule(new FileSystemAccessRule(usu, FileSystemRights.ReadAndExecute, h, PropagationFlags.None, AccessControlType.Allow));
            Directory.SetAccessControl(Lugar.Dados, s);
            foreach (string f in Directory.GetFiles(Lugar.Dados))
            {
                FileSecurity a = new FileSecurity();
                a.SetOwner(adm);
                a.SetAccessRuleProtection(false, false);
                File.SetAccessControl(f, a);
            }
        }

        public static void FecharResidentes()
        {
            Canal.Pedir("sair", 500);
            int eu = Process.GetCurrentProcess().Id;
            for (int i = 0; i < 25; i++)
            {
                List<Process> l = Process.GetProcessesByName("Arranque").Where(p => p.Id != eu && string.Equals(Nativo.CaminhoDoProcesso(p.Id), Lugar.Executavel, StringComparison.OrdinalIgnoreCase)).ToList();
                if (l.Count == 0) return;
                if (i == 15) foreach (Process p in l) try { p.Kill(); } catch (Exception) { }
                Thread.Sleep(200);
            }
        }

        public static void Remover(bool apagarLista)
        {
            foreach (Item i in Lista.Todos) ApagarAtalho(i);
            FecharResidentes();
            Preparar("uninstall");
            Tarefas.Apagar();
            try { File.Delete(AtalhoDoMenu); } catch (IOException) { }
            Registry.LocalMachine.DeleteSubKeyTree(ChaveRemover, false);
            if (apagarLista && Directory.Exists(Lugar.Dados)) Directory.Delete(Lugar.Dados, true);
            else Diario.Anotar("Desinstalado. A lista de programas ficou guardada em " + Lugar.Arquivo);
            if (!Directory.Exists(Lugar.Programas)) return;
            if (!Lugar.RodandoInstalado) { ApagarPasta(); return; }
            string copia = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "Temp", "Arranque-remover-" + Guid.NewGuid().ToString("N").Substring(0, 6) + ".exe");
            File.Copy(Lugar.Este, copia, true);
            ProcessStartInfo s = new ProcessStartInfo(copia, "/limpar " + Process.GetCurrentProcess().Id);
            s.UseShellExecute = false;
            Process.Start(s);
        }

        public static void Limpar(int pid)
        {
            try { using (Process p = Process.GetProcessById(pid)) p.WaitForExit(15000); }
            catch (ArgumentException) { }
            ApagarPasta();
            Nativo.MoveFileExW(Lugar.Este, null, 4);
        }

        static void ApagarPasta()
        {
            for (int i = 0; i < 20 && Directory.Exists(Lugar.Programas); i++)
            {
                try { Directory.Delete(Lugar.Programas, true); }
                catch (IOException) { Thread.Sleep(300); }
                catch (UnauthorizedAccessException) { Thread.Sleep(300); }
            }
        }

        public static string CriarAtalho(Item i)
        {
            string pasta = Environment.GetFolderPath(Environment.SpecialFolder.CommonDesktopDirectory);
            string arquivo = Atalhos.Nosso(i.Atalho, i.Id) ? i.Atalho : Atalhos.NomeLivre(pasta, i.Nome);
            string icone = Alvo.Resolver(i).Icone;
            Atalhos.Criar(arquivo, Lugar.Executavel, "/abrir " + i.Id, icone.Length > 0 ? icone : Lugar.Executavel, 0, i.Nome + ", pelo Arranque");
            return arquivo;
        }

        public static void ApagarAtalho(Item i)
        {
            if (!Atalhos.Nosso(i.Atalho, i.Id)) return;
            try { File.Delete(i.Atalho); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }
}
