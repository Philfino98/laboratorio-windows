using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Windows.Forms;

static class Erp
{
    [DllImport("wtsapi32.dll", CharSet = CharSet.Unicode)]
    static extern bool WTSQuerySessionInformationW(IntPtr s, int sessao, int classe, out IntPtr dados, out int n);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct WTSINFO
    {
        public int State, SessionId, IncomingBytes, OutgoingBytes, IncomingFrames, OutgoingFrames, IncomingCompressedBytes, OutgoingCompressedBytes;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string WinStationName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 17)]
        public string Domain;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 21)]
        public string UserName;
        public long ConnectTime, DisconnectTime, LastInputTime, LogonTime, CurrentTime;
    }

    static double DesdeAEntrada()
    {
        IntPtr p;
        int n;
        if (!WTSQuerySessionInformationW(IntPtr.Zero, -1, 24, out p, out n)) return -1;
        WTSINFO i = (WTSINFO)Marshal.PtrToStructure(p, typeof(WTSINFO));
        return (DateTime.Now - DateTime.FromFileTime(i.LogonTime)).TotalSeconds;
    }

    static string nome = "erp";

    static void Anotar(string t)
    {
        try
        {
            using (Process p = Process.GetCurrentProcess())
                File.AppendAllText(@"C:\lab\programas.log", string.Format("{0:HH:mm:ss.fff}\t{1}\t{2}\t{3:0.00}\tadmin={4}\tprioridade={5}\tpid={6}\r\n", DateTime.Now, nome, t, DesdeAEntrada(), new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator), p.PriorityClass, p.Id));
        }
        catch (Exception) { }
    }

    [STAThread]
    static void Main(string[] a)
    {
        bool login = false, dono = false, fixa = false, erro = false, livre = false, junto = false, filha = false;
        foreach (string x in a)
        {
            if (x == "/login") login = true;
            else if (x == "/dono") dono = true;
            else if (x == "/fixa") fixa = true;
            else if (x == "/erro") erro = true;
            else if (x == "/livre") livre = true;
            else if (x == "/junto") junto = true;
            else if (x == "/filha") filha = true;
            else nome = x;
        }
        Anotar("comecou");
        Application.EnableVisualStyles();
        if (login)
        {
            Form l = new Form { Text = "Entrar - " + nome, FormBorderStyle = FormBorderStyle.FixedDialog, MaximizeBox = false, MinimizeBox = false, ClientSize = new Size(320, 160), StartPosition = FormStartPosition.CenterScreen };
            if (livre) { l.FormBorderStyle = FormBorderStyle.Sizable; l.MaximizeBox = true; }
            l.Controls.Add(new Label { Text = "Usuário e senha do sistema", AutoSize = true, Location = new Point(30, 30) });
            Timer t = new Timer { Interval = 4000 };
            t.Tick += delegate { t.Stop(); l.Close(); };
            l.Shown += delegate { Anotar("login na tela"); t.Start(); };
            l.ShowDialog();
        }
        Form f = new Form { Text = "Janela de " + nome, ClientSize = new Size(700, 440), StartPosition = FormStartPosition.CenterScreen, BackColor = Color.FromArgb(230, 236, 250) };
        if (fixa) { f.FormBorderStyle = FormBorderStyle.FixedDialog; f.MaximizeBox = false; }
        f.Controls.Add(new Label { Text = nome, AutoSize = true, Location = new Point(40, 40), Font = new Font("Segoe UI", 28) });
        f.Controls.Add(new Label { Text = "canto de baixo", AutoSize = true, Anchor = AnchorStyles.Bottom | AnchorStyles.Right, Location = new Point(590, 410) });
        if (dono)
        {
            Form d = new Form { Text = "dona invisivel", ShowInTaskbar = false };
            IntPtr h = d.Handle;
            f.Owner = d;
        }
        if (junto)
        {
            Form c = new Form { Text = "Carregando " + nome, ClientSize = new Size(420, 200), StartPosition = FormStartPosition.CenterScreen };
            c.Show();
            Timer t = new Timer { Interval = 9000 };
            t.Tick += delegate { t.Stop(); c.Close(); };
            t.Start();
            DateTime fim = DateTime.Now.AddSeconds(3);
            while (DateTime.Now < fim) { Application.DoEvents(); System.Threading.Thread.Sleep(20); }
        }
        if (filha)
        {
            Timer t = new Timer { Interval = 8000 };
            t.Tick += delegate { t.Stop(); new Form { Text = "Relatorio de " + nome, ClientSize = new Size(520, 300), StartPosition = FormStartPosition.CenterScreen, BackColor = Color.White }.Show(); };
            f.Shown += delegate { t.Start(); };
        }
        f.Shown += delegate { Anotar("janela na tela"); if (erro) MessageBox.Show(f, "Mensagem de " + nome); };
        Application.Run(f);
        Anotar("fechou");
    }
}
