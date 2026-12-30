using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows.Forms;

namespace Arranque
{
    class ListaDeProgramas : ListBox
    {
        public ListaDeProgramas()
        {
            DrawMode = DrawMode.OwnerDrawFixed;
            ItemHeight = Medida.E(44);
            BorderStyle = BorderStyle.None;
            IntegralHeight = false;
            BackColor = Cores.Cartao;
            Font = Letras.Normal;
        }

        protected override void OnDrawItem(DrawItemEventArgs e)
        {
            if (e.Index < 0 || e.Index >= Items.Count) return;
            Oferta o = (Oferta)Items[e.Index];
            bool sel = (e.State & DrawItemState.Selected) != 0;
            using (SolidBrush b = new SolidBrush(sel ? Cores.MarcaClara : Cores.Cartao)) e.Graphics.FillRectangle(b, e.Bounds);
            int l = Medida.E(28), m = Medida.E(12);
            if (o.Icone != null) e.Graphics.DrawImage(o.Icone, new Rectangle(e.Bounds.X + m, e.Bounds.Y + (e.Bounds.Height - l) / 2, l, l));
            int x = e.Bounds.X + m + l + m, w = e.Bounds.Right - x - m;
            TextRenderer.DrawText(e.Graphics, o.Nome, Letras.Normal, new Rectangle(x, e.Bounds.Y + Medida.E(4), w, Medida.E(19)), sel ? Cores.SobreMarcaClara : Cores.Texto, Desenho.Texto);
            TextRenderer.DrawText(e.Graphics, o.Detalhe, Letras.Pequena, new Rectangle(x, e.Bounds.Y + Medida.E(22), w, Medida.E(17)), sel ? Cores.SobreMarcaClara : Cores.Suave, Desenho.Texto | TextFormatFlags.PathEllipsis);
            if (Focused && sel) ControlPaint.DrawFocusRectangle(e.Graphics, e.Bounds);
        }
    }

    class JanelaAdicionar : JanelaBase
    {
        public Item Escolhido;
        readonly TextBox busca = new TextBox();
        readonly ListaDeProgramas lista = new ListaDeProgramas();
        readonly Rotulo espera;
        readonly Botao ok;
        readonly Thread unidades = new Thread(Unidades.Garantir);
        List<Oferta> todos = new List<Oferta>();
        bool fechou, leu;

        public JanelaAdicionar()
        {
            Dialogo(560, 600, "Adicionar programa");
            int m = Medida.E(20), l = ClientSize.Width - 2 * m;
            Rotulo r = new Rotulo("Escolha o programa ou procure pelo nome", Letras.Normal, Cores.Suave);
            r.SetBounds(m, Medida.E(16), l, Medida.E(20));
            busca.SetBounds(m, r.Bottom + Medida.E(6), l, Medida.E(26));
            busca.Font = Letras.Nome;
            busca.AccessibleName = "Procurar pelo nome";
            busca.TextChanged += delegate { Filtrar(); };
            busca.KeyDown += delegate (object s, KeyEventArgs e)
            {
                if (lista.Items.Count == 0 || (e.KeyCode != Keys.Down && e.KeyCode != Keys.Up)) return;
                lista.SelectedIndex = Math.Max(0, Math.Min(lista.Items.Count - 1, lista.SelectedIndex + (e.KeyCode == Keys.Down ? 1 : -1)));
                e.Handled = true;
            };
            ok = NovoBotao("Adicionar", Estilo.Principal, Escolher);
            ok.Enabled = false;
            Rodape(ok, NovoBotao("Cancelar", Estilo.Secundario, delegate { DialogResult = DialogResult.Cancel; }));
            Botao procurar = NovoBotao("Procurar no computador…", Estilo.Secundario, Procurar);
            procurar.Location = new Point(m, ok.Top);
            Controls.Add(procurar);
            lista.SetBounds(m, busca.Bottom + Medida.E(10), l, ok.Top - Medida.E(16) - busca.Bottom - Medida.E(10));
            lista.AccessibleName = "Programas instalados";
            lista.SelectedIndexChanged += delegate { ok.Enabled = lista.SelectedIndex >= 0; };
            lista.DoubleClick += delegate { Escolher(); };
            espera = new Rotulo("Lendo os programas instalados…", Letras.Normal, Cores.Suave);
            espera.Alinhar = TextFormatFlags.HorizontalCenter;
            espera.SetBounds(m, lista.Top + Medida.E(120), l, Medida.E(24));
            Controls.AddRange(new Control[] { r, busca, espera, lista });
            espera.BringToFront();
            busca.TabIndex = 0;
            lista.TabIndex = 1;
            unidades.IsBackground = true;
            Shown += delegate { busca.Focus(); Ler(); unidades.Start(); };
            FormClosed += delegate { fechou = true; };
        }

        void Ler()
        {
            Thread t = new Thread(delegate ()
            {
                List<Oferta> l = Catalogo.Programas();
                NaTela(delegate { todos = l; leu = true; Filtrar(); });
                foreach (Oferta o in l)
                {
                    if (fechou) return;
                    Bitmap b = Icones.De(o.Virar(), Medida.E(28));
                    Oferta x = o;
                    NaTela(delegate { x.Icone = b; int n = lista.Items.IndexOf(x); if (n >= 0) lista.Invalidate(lista.GetItemRectangle(n)); });
                }
            });
            t.SetApartmentState(ApartmentState.STA);
            t.IsBackground = true;
            t.Start();
        }

        void NaTela(Action a)
        {
            try { if (!fechou && IsHandleCreated) BeginInvoke(a); }
            catch (InvalidOperationException) { }
        }

        void Filtrar()
        {
            string[] p = busca.Text.ToLowerInvariant().Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
            object antes = lista.SelectedItem;
            lista.BeginUpdate();
            lista.Items.Clear();
            foreach (Oferta o in todos) if (p.All(x => o.Nome.ToLowerInvariant().Contains(x) || o.Detalhe.ToLowerInvariant().Contains(x))) lista.Items.Add(o);
            if (lista.Items.Count > 0) lista.SelectedIndex = Math.Max(0, antes == null ? 0 : lista.Items.IndexOf(antes));
            lista.EndUpdate();
            espera.Visible = lista.Items.Count == 0;
            if (leu) espera.Text = todos.Count == 0 ? "Não achei programas no menu Iniciar. Use Procurar no computador." : "Nenhum programa com esse nome. Use Procurar no computador.";
            ok.Enabled = lista.SelectedIndex >= 0;
        }

        void Escolher()
        {
            Oferta o = lista.SelectedItem as Oferta;
            if (o == null) return;
            Escolhido = o.Virar();
            DialogResult = DialogResult.OK;
        }

        void Procurar()
        {
            Cursor = Cursors.WaitCursor;
            unidades.Join(4000);
            Cursor = Cursors.Default;
            using (OpenFileDialog d = new OpenFileDialog())
            {
                d.Title = "Escolha o programa, o atalho ou o arquivo";
                d.Filter = "Programas, atalhos e documentos|*.exe;*.lnk;*.bat;*.cmd;*.msc;*.appref-ms;*.jar;*.xlsx;*.xlsm;*.xlsb;*.xls;*.ods;*.csv;*.docx;*.doc;*.odt;*.pptx;*.ppsx;*.ppt;*.pps;*.odp;*.accdb;*.mdb;*.pdf;*.html|Todos os arquivos|*.*";
                d.DereferenceLinks = false;
                if (d.ShowDialog(this) != DialogResult.OK) return;
                Escolhido = DoArquivo(d.FileName);
                DialogResult = DialogResult.OK;
            }
        }

        public static Item DoArquivo(string f)
        {
            Item i = new Item();
            i.Nome = Path.GetFileNameWithoutExtension(f);
            i.Caminho = f;
            string ext = Path.GetExtension(f).ToLowerInvariant();
            if (ext == ".lnk")
            {
                DadosDoAtalho d = Atalhos.Ler(f);
                if (d.Alvo.Length > 0 && File.Exists(d.Alvo))
                {
                    i.Caminho = d.Alvo;
                    i.Parametros = d.Parametros;
                    i.Pasta = d.Pasta;
                }
            }
            else if (ext == ".exe")
            {
                try
                {
                    string n = System.Diagnostics.FileVersionInfo.GetVersionInfo(f).FileDescription;
                    if (!string.IsNullOrWhiteSpace(n) && n.Trim().Length < 60) i.Nome = n.Trim();
                }
                catch (Exception) { }
            }
            return i;
        }
    }

    class JanelaSite : JanelaBase
    {
        public Item Escolhido;
        readonly TextBox endereco = new TextBox(), nome = new TextBox();
        readonly ComboBox qual = new ComboBox();
        readonly List<Oferta> navegadores = Catalogo.Navegadores();
        readonly Botao ok;
        bool mexeuNoNome;

        public JanelaSite()
        {
            Dialogo(460, 290, "Adicionar site");
            int m = Medida.E(20), l = ClientSize.Width - 2 * m, y = Medida.E(16);
            y = Campo("Endereço do site", endereco, y, l, m);
            y = Campo("Nome na lista", nome, y, l, m);
            y = Campo("Navegador", qual, y, l, m);
            qual.DropDownStyle = ComboBoxStyle.DropDownList;
            foreach (Oferta o in navegadores) qual.Items.Add(o.Nome);
            if (qual.Items.Count > 0) qual.SelectedIndex = 0;
            ok = NovoBotao("Adicionar", Estilo.Principal, Escolher);
            ok.Enabled = false;
            Rodape(ok, NovoBotao("Cancelar", Estilo.Secundario, delegate { DialogResult = DialogResult.Cancel; }));
            endereco.TextChanged += delegate
            {
                Uri u = Endereco();
                if (!mexeuNoNome) nome.Text = u == null ? "" : u.Host.Replace("www.", "");
                mexeuNoNome = mexeuNoNome && nome.Text.Length > 0;
                ok.Enabled = u != null && qual.SelectedIndex >= 0;
            };
            nome.KeyPress += delegate { mexeuNoNome = true; };
            Shown += delegate { endereco.Focus(); };
        }

        int Campo(string texto, Control c, int y, int l, int m)
        {
            Rotulo r = new Rotulo(texto, Letras.Normal, Cores.Suave);
            r.SetBounds(m, y, l, Medida.E(20));
            c.SetBounds(m, r.Bottom + Medida.E(2), l, Medida.E(26));
            c.Font = Letras.Normal;
            c.AccessibleName = texto;
            Controls.Add(r);
            Controls.Add(c);
            return c.Bottom + Medida.E(12);
        }

        Uri Endereco()
        {
            string t = endereco.Text.Trim();
            if (t.Length == 0 || t.IndexOf(' ') >= 0 || t.IndexOf('"') >= 0) return null;
            if (t.IndexOf("://", StringComparison.Ordinal) < 0) t = "https://" + t;
            Uri u;
            return Uri.TryCreate(t, UriKind.Absolute, out u) && (u.Scheme == "http" || u.Scheme == "https" || u.Scheme == "file") && (u.Host.IndexOf('.') > 0 || u.Host == "localhost" || u.IsFile || t.StartsWith("http://", StringComparison.OrdinalIgnoreCase)) ? u : null;
        }

        void Escolher()
        {
            Uri u = Endereco();
            if (u == null || qual.SelectedIndex < 0) return;
            Oferta n = navegadores[qual.SelectedIndex];
            Item i = n.Virar();
            i.Nome = nome.Text.Trim().Length > 0 ? nome.Text.Trim() : u.Host;
            i.Parametros = "--new-window \"" + u.AbsoluteUri + "\"";
            if (Path.GetFileName(n.Caminho).Equals("firefox.exe", StringComparison.OrdinalIgnoreCase)) i.Parametros = "-new-window \"" + u.AbsoluteUri + "\"";
            Escolhido = i;
            DialogResult = DialogResult.OK;
        }
    }

    class JanelaInstalar : JanelaBase
    {
        public bool ApagarLista;

        JanelaInstalar(string titulo, string texto, string acao, bool remover)
        {
            Dialogo(460, 200, "Arranque");
            StartPosition = FormStartPosition.CenterScreen;
            ShowInTaskbar = true;
            int m = Medida.E(24), l = ClientSize.Width - 2 * m;
            PictureBox f = new PictureBox();
            f.SizeMode = PictureBoxSizeMode.Zoom;
            f.Image = new Icon(Icones.Programa, Medida.E(48), Medida.E(48)).ToBitmap();
            f.SetBounds(m, m, Medida.E(48), Medida.E(48));
            Rotulo t = new Rotulo(titulo, Letras.Titulo, Cores.Texto);
            t.SetBounds(f.Right + Medida.E(16), m, l - f.Width - Medida.E(16), Medida.E(48));
            Rotulo c = new Rotulo(texto, Letras.Normal, Cores.Suave);
            c.Quebrar = true;
            c.SetBounds(m, f.Bottom + Medida.E(16), l, c.AlturaPara(l));
            Controls.AddRange(new Control[] { f, t, c });
            int y = c.Bottom;
            if (remover)
            {
                Marcador k = new Marcador();
                k.Text = "Apagar também a minha lista de programas";
                k.AccessibleName = k.Text;
                k.Font = Letras.Normal;
                k.SetBounds(m, y + Medida.E(12), l, Medida.E(26));
                k.CheckedChanged += delegate { ApagarLista = k.Checked; };
                Controls.Add(k);
                y = k.Bottom;
            }
            Botao p = NovoBotao(acao, Estilo.Principal, delegate { DialogResult = DialogResult.OK; });
            ClientSize = new Size(ClientSize.Width, y + Medida.E(24) + p.Height + Medida.E(20));
            Rodape(p, NovoBotao("Cancelar", Estilo.Secundario, delegate { DialogResult = DialogResult.Cancel; }));
            Shown += delegate { Nativo.TrazerParaFrente(Handle); p.Focus(); };
        }

        static void Medir()
        {
            using (Form f = new Form())
            {
                int d = Nativo.Dpi(f.Handle);
                if (d > 0) Medida.Fator = d / 96f;
            }
        }

        public static bool Instalar()
        {
            Medir();
            bool antes = Lugar.Instalado, guardada = File.Exists(Lugar.Arquivo);
            string texto = antes ? "Troca o Arranque instalado por esta versão. A sua lista de programas continua como está."
                : "O Arranque fica em Arquivos de Programas e abre junto com o Windows para chamar os programas que você escolher. Só esta instalação pede autorização.";
            if (!antes && guardada) texto += Instalador.DadosConfiaveis ? "\r\n\r\nAchei a sua lista de antes. Os programas voltam como estavam."
                : "\r\n\r\nAchei uma lista que não foi guardada por um administrador. Os programas voltam, mas sem a permissão de administrador.";
            using (JanelaInstalar j = new JanelaInstalar(antes ? "Atualizar o Arranque" : "Instalar o Arranque", texto, antes ? "Atualizar" : "Instalar", false)) return j.ShowDialog() == DialogResult.OK;
        }

        public static bool Remover(out bool apagarLista)
        {
            Medir();
            using (JanelaInstalar j = new JanelaInstalar("Desinstalar o Arranque", "Os programas da lista param de abrir com o Windows e continuam instalados. A lista fica guardada para o caso de você instalar de novo.", "Desinstalar", true))
            {
                bool sim = j.ShowDialog() == DialogResult.OK;
                apagarLista = j.ApagarLista;
                return sim;
            }
        }
    }
}
