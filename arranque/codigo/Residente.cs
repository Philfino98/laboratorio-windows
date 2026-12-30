using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace Arranque
{
    class Residente : ApplicationContext
    {
        public static Residente Atual;
        public readonly Vigia Vigia = new Vigia();
        readonly NotifyIcon icone = new NotifyIcon();
        readonly Dictionary<string, NotifyIcon> soltos = new Dictionary<string, NotifyIcon>();
        readonly Control fila = new Control();
        JanelaPrincipal janela;
        bool saindo;

        public Residente(bool noArranque)
        {
            Atual = this;
            fila.CreateControl();
            IntPtr h = fila.Handle;
            Diario.Anotar("Arranque " + Lugar.Versao + " ligado" + (noArranque ? " junto com o Windows, " + Sessao.SegundosDesdeAEntrada().ToString("0.0", System.Globalization.CultureInfo.InvariantCulture) + " s depois da entrada" : "") + (Sessao.Elevado ? ", como administrador" : ", sem administrador"));
            icone.Icon = new Icon(Icones.Programa, SystemInformation.SmallIconSize);
            icone.Text = "Arranque";
            icone.ContextMenuStrip = new ContextMenuStrip();
            icone.ContextMenuStrip.Opening += delegate (object s, System.ComponentModel.CancelEventArgs e) { MontarMenu(icone.ContextMenuStrip); e.Cancel = false; };
            icone.MouseClick += delegate (object s, MouseEventArgs e) { if (e.Button == MouseButtons.Left) AbrirJanela(); };
            icone.Visible = true;
            Vigia.Mudou += delegate (string id) { NaTela(delegate { Atualizar(id); }); };
            Vigia.Comecar();
            Canal.Escutar(Responder);
            if (noArranque)
            {
                Thread t = new Thread(Arrancar);
                t.SetApartmentState(ApartmentState.STA);
                t.IsBackground = true;
                t.Start();
            }
            else ThreadPool.QueueUserWorkItem(delegate
            {
                Tarefas.Ajustar();
                if (Lista.Todos.Any(ForaDoAlcance)) Unidades.Garantir();
            });
        }

        void NaTela(Action a)
        {
            try { fila.BeginInvoke(a); }
            catch (InvalidOperationException) { }
        }

        string Responder(string pedido)
        {
            if (pedido == "mostrar") { NaTela(AbrirJanela); return "ok"; }
            if (pedido == "sair") { NaTela(Sair); return "ok"; }
            if (pedido == "estado") return Relatorio();
            if (pedido.StartsWith("abrir ", StringComparison.Ordinal))
            {
                Item i = Lista.Achar(pedido.Substring(6).Trim());
                if (i == null) return "erro Este programa não está mais na lista do Arranque.";
                Execucao e = Vigia.Abrir(i, false, false);
                return e.Erro.Length > 0 ? "erro " + e.Erro : "ok";
            }
            return "erro pedido desconhecido";
        }

        string Relatorio()
        {
            StringBuilder s = new StringBuilder();
            foreach (Item i in Lista.Todos)
            {
                string d;
                Situacao x = Vigia.Estado(i.Id, out d);
                s.AppendLine(i.Id + "\t" + i.Nome + "\t" + x + "\t" + d);
            }
            return s.ToString();
        }

        void Arrancar()
        {
            try
            {
                uint mexeu = Nativo.UltimaEntrada();
                List<Item> l = Lista.Todos.Where(i => i.Quando != Quando.Manual).ToList();
                if (l.Count == 0) return;
                if (l.Any(ForaDoAlcance))
                {
                    Thread t = new Thread(Unidades.Garantir);
                    t.IsBackground = true;
                    t.Start();
                    t.Join(8000);
                }
                List<Item> faltam = new List<Item>();
                List<Execucao> primeiros = new List<Execucao>();
                foreach (Item i in l.Where(x => x.Quando == Quando.Maxima)) Tentar(i, true, faltam, primeiros);
                Esperar(primeiros, 25000);
                foreach (Execucao e in primeiros) EsperarF11(e);
                EsperarBarra(20000);
                List<Execucao> outros = new List<Execucao>();
                foreach (Item i in l.Where(x => x.Quando == Quando.Inicio))
                {
                    int n = outros.Count;
                    Tentar(i, false, faltam, outros);
                    if (outros.Count == n) continue;
                    outros[n].TemJanela.WaitOne(5000);
                    EsperarF11(outros[n]);
                }
                Esperar(outros, 15000);
                List<Execucao> todos = primeiros.Concat(outros).ToList();
                for (int fim = Environment.TickCount + 12000; Environment.TickCount - fim < 0 && !todos.All(Vigia.Assentou);) Thread.Sleep(200);
                Item frente = l.Where(i => i.Tela != Tela.Fundo).OrderBy(i => i.Quando == Quando.Maxima ? 0 : 1).FirstOrDefault();
                if (frente != null && l.Count > 1)
                {
                    Thread.Sleep(1500);
                    uint ultima = Nativo.UltimaEntrada();
                    if (ultima == mexeu || ultima == Nativo.EntradaNossa || Environment.TickCount - (int)ultima > 4000) Vigia.Trazer(frente.Id);
                    Thread.Sleep(700);
                    Vigia.PararDePiscar();
                }
                for (int fim = Environment.TickCount + 180000; faltam.Count > 0 && Environment.TickCount - fim < 0;)
                {
                    Thread.Sleep(3000);
                    Unidades.Garantir();
                    foreach (Item i in faltam.Where(x => !ForaDoAlcance(x)).ToList())
                    {
                        faltam.Remove(i);
                        Vigia.Abrir(i, i.Quando == Quando.Maxima, true);
                    }
                }
                foreach (Item i in faltam) Vigia.Abrir(i, false, true);
                Diario.Anotar("Arranque completo");
            }
            catch (Exception e) { Diario.Anotar("Arranque: " + e); }
        }

        static bool ForaDoAlcance(Item i)
        {
            return i.Tipo == Tipo.Arquivo && !File.Exists(Environment.ExpandEnvironmentVariables(i.Caminho));
        }

        void Tentar(Item i, bool prioridade, List<Item> faltam, List<Execucao> feitos)
        {
            if (ForaDoAlcance(i)) { faltam.Add(i); Diario.Anotar(i.Nome + ": ainda não achei " + i.Caminho + ", tento de novo daqui a pouco"); return; }
            feitos.Add(Vigia.Abrir(i, prioridade, true));
        }

        static void Esperar(List<Execucao> l, int ms)
        {
            int fim = Environment.TickCount + ms;
            foreach (Execucao e in l) e.TemJanela.WaitOne(Math.Max(0, fim - Environment.TickCount));
        }

        void EsperarF11(Execucao e)
        {
            if (e.Item.Tela != Tela.Full || !Alvo.Navegador(e.Exe) || e.PrimeiraJanela == 0) return;
            for (int fim = Environment.TickCount + 4000; Environment.TickCount - fim < 0 && !Vigia.Assentou(e);) Thread.Sleep(100);
        }

        static void EsperarBarra(int ms)
        {
            for (int fim = Environment.TickCount + ms; Environment.TickCount - fim < 0 && Nativo.FindWindowW("Shell_TrayWnd", null) == IntPtr.Zero;) Thread.Sleep(150);
        }

        public void AbrirJanela()
        {
            if (janela == null || janela.IsDisposed)
            {
                janela = new JanelaPrincipal();
                janela.FormClosed += delegate { janela = null; };
            }
            janela.Show();
            if (janela.WindowState == FormWindowState.Minimized) janela.WindowState = FormWindowState.Normal;
            Nativo.TrazerParaFrente(janela.Handle);
        }

        void Atualizar(string id)
        {
            if (saindo) return;
            string d;
            Item i = Lista.Achar(id);
            Situacao s = Vigia.Estado(id, out d);
            bool quer = i != null && i.Tela == Tela.Fundo && (s == Situacao.Escondido || s == Situacao.Aberto);
            NotifyIcon n;
            if (quer && !soltos.ContainsKey(id)) Soltar(i);
            else if (!quer && soltos.TryGetValue(id, out n)) { n.Visible = false; n.Dispose(); soltos.Remove(id); }
            if (janela != null) janela.Atualizar(id);
        }

        void Soltar(Item i)
        {
            NotifyIcon n = new NotifyIcon();
            Bitmap b = Icones.De(i, SystemInformation.SmallIconSize.Width);
            n.Icon = b == null ? Icones.Programa : Icon.FromHandle(new Bitmap(b, SystemInformation.SmallIconSize).GetHicon());
            n.Text = i.Nome.Length > 60 ? i.Nome.Substring(0, 60) : i.Nome;
            string id = i.Id;
            n.ContextMenuStrip = new ContextMenuStrip();
            n.ContextMenuStrip.Items.Add("Mostrar", null, delegate { Vigia.Mostrar(id); });
            n.ContextMenuStrip.Items.Add("Esconder", null, delegate { Vigia.Esconder(id); });
            n.ContextMenuStrip.Items.Add(new ToolStripSeparator());
            n.ContextMenuStrip.Items.Add("Fechar o programa", null, delegate { Vigia.Fechar(id); });
            n.MouseClick += delegate (object s, MouseEventArgs e)
            {
                string d;
                if (e.Button != MouseButtons.Left) return;
                if (Vigia.Estado(id, out d) == Situacao.Escondido) Vigia.Mostrar(id); else Vigia.Esconder(id);
            };
            n.Visible = true;
            soltos[i.Id] = n;
        }

        void MontarMenu(ContextMenuStrip m)
        {
            m.Items.Clear();
            foreach (Item i in Lista.Todos)
            {
                Item item = i;
                string d;
                Situacao s = Vigia.Estado(i.Id, out d);
                ToolStripMenuItem p = new ToolStripMenuItem(i.Nome.Replace("&", "&&"), Icones.De(i, 16));
                bool aberto = s == Situacao.Aberto || s == Situacao.Escondido;
                p.DropDownItems.Add(aberto ? "Mostrar" : "Abrir", null, delegate { ThreadPool.QueueUserWorkItem(delegate { Vigia.Abrir(item, false, false); }); });
                if (s == Situacao.Aberto) p.DropDownItems.Add("Esconder", null, delegate { Vigia.Esconder(item.Id); });
                p.DropDownItems.Add(new ToolStripSeparator());
                string[] nomes = { "Janela", "Tela cheia", "Full screen", "Segundo plano" };
                for (int k = 0; k < nomes.Length; k++)
                {
                    Tela t = (Tela)k;
                    ToolStripMenuItem o = new ToolStripMenuItem(nomes[k], null, delegate { Trocar(item.Id, delegate (Item x) { x.Tela = t; }); });
                    o.Checked = item.Tela == t;
                    p.DropDownItems.Add(o);
                }
                if (aberto)
                {
                    p.DropDownItems.Add(new ToolStripSeparator());
                    p.DropDownItems.Add("Fechar o programa", null, delegate { Vigia.Fechar(item.Id); });
                }
                m.Items.Add(p);
            }
            if (m.Items.Count > 0) m.Items.Add(new ToolStripSeparator());
            ToolStripItem a = m.Items.Add("Abrir o Arranque", null, delegate { AbrirJanela(); });
            a.Font = new Font(a.Font, FontStyle.Bold);
            m.Items.Add("Sair", null, delegate { Sair(); });
        }

        public void Trocar(string id, Action<Item> mudanca)
        {
            List<Item> l = Lista.Todos;
            Item i = l.FirstOrDefault(x => x.Id == id);
            if (i == null) return;
            mudanca(i);
            Lista.Gravar(l);
            Tarefas.Ajustar();
            Vigia.Aplicar(i);
            Atualizar(id);
        }

        public void Desfazer(ICollection<string> ids)
        {
            List<Item> l = Lista.Todos;
            foreach (Item i in l.Where(x => ids.Contains(x.Id)))
            {
                Instalador.ApagarAtalho(i);
                Vigia.Soltar(i.Id);
                Diario.Anotar("Desfeito: " + i.Nome);
            }
            Lista.Gravar(l.Where(x => !ids.Contains(x.Id)));
            Tarefas.Ajustar();
            foreach (string id in ids) Atualizar(id);
        }

        void Sair()
        {
            if (saindo) return;
            saindo = true;
            Vigia.SoltarTodos();
            foreach (NotifyIcon n in soltos.Values) { n.Visible = false; n.Dispose(); }
            icone.Visible = false;
            icone.Dispose();
            Diario.Anotar("Arranque desligado");
            if (janela != null) janela.Close();
            ExitThread();
        }
    }
}
