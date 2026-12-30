using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace Arranque
{
    class Cartao : Panel
    {
        public readonly string Id;
        readonly JanelaPrincipal janela;
        readonly Marcador marcador = new Marcador();
        readonly PictureBox figura = new PictureBox();
        readonly Rotulo nome, caminho, resumo, estado, aviso;
        readonly Botao abrir, subir, descer, mais;
        readonly Segmentos quando, permissao, tela;
        readonly Ligacao atalho;
        readonly Rotulo[] legendas;

        public bool Marcado { get { return marcador.Checked; } }

        bool semAtalho;

        public Cartao(Item i, JanelaPrincipal dona, ToolTip dica)
        {
            Id = i.Id;
            janela = dona;
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            BackColor = Cores.Cartao;
            AccessibleName = i.Nome;
            AccessibleRole = AccessibleRole.Grouping;
            marcador.AccessibleName = "Selecionar " + i.Nome;
            marcador.CheckedChanged += delegate { janela.Contar(); };
            dica.SetToolTip(marcador, "Selecionar para desfazer");
            figura.SizeMode = PictureBoxSizeMode.Zoom;
            nome = new Rotulo(i.Nome, Letras.Nome, Cores.Texto);
            caminho = new Rotulo("", Letras.Pequena, Cores.Suave);
            resumo = new Rotulo("", Letras.Pequena, Cores.Suave);
            estado = new Rotulo("", Letras.Pequena, Cores.Marca);
            aviso = new Rotulo("", Letras.Pequena, Cores.Aviso);
            abrir = NovoBotao("Abrir agora", Figura.Nenhuma, Estilo.Secundario, "", delegate { janela.AbrirAgora(Id); }, dica);
            subir = NovoBotao("", Figura.Subir, Estilo.Discreto, "Abrir antes: subir na ordem", delegate { janela.Mover(Id, -1); }, dica);
            descer = NovoBotao("", Figura.Descer, Estilo.Discreto, "Abrir depois: descer na ordem", delegate { janela.Mover(Id, 1); }, dica);
            mais = NovoBotao("", Figura.Pontos, Estilo.Discreto, "Mais opções", delegate { janela.MenuDe(Id, mais); }, dica);
            quando = new Segmentos("Abrir", new[] { "Manual", "Com o Windows", "Prioridade máxima" }, new[] { 76, 118, 134 }, new[] { "Só abre quando você clicar", "Abre sozinho quando alguém entra no Windows", "Abre antes dos outros e com mais processador até carregar" }, dica);
            permissao = new Segmentos("Permissão", new[] { "Normal", "Administrador" }, new[] { 74, 110 }, new[] { "Abre como qualquer programa", "Abre como administrador, sem a pergunta de Sim ou Não" }, dica);
            tela = new Segmentos("Tela", new[] { "Janela", "Tela cheia", "Full screen", "Segundo plano" }, new[] { 76, 88, 92, 116 }, new[] { "Abre em uma janela comum", "Abre maximizado, com a barra do Windows visível", "Ocupa a tela inteira, sem bordas, como o F11", "Abre escondido na setinha ao lado do relógio" }, dica);
            quando.Escolheu += delegate (int v) { janela.Trocar(Id, delegate (Item x) { x.Quando = (Quando)v; }); };
            permissao.Escolheu += delegate (int v) { janela.Trocar(Id, delegate (Item x) { x.Admin = v == 1; }); };
            tela.Escolheu += delegate (int v) { janela.Trocar(Id, delegate (Item x) { x.Tela = (Tela)v; }); };
            atalho = new Ligacao("Criar atalho na área de trabalho");
            atalho.Click += delegate { janela.CriarAtalho(Id); };
            legendas = new[] { new Rotulo("Abrir", Letras.Normal, Cores.Suave), new Rotulo("Permissão", Letras.Normal, Cores.Suave), new Rotulo("Tela", Letras.Normal, Cores.Suave) };
            Controls.AddRange(new Control[] { marcador, figura, nome, estado, caminho, abrir, subir, descer, mais, legendas[0], quando, legendas[1], permissao, legendas[2], tela, resumo, atalho, aviso });
            Mostrar(i, true);
        }

        static Botao NovoBotao(string texto, Figura f, Estilo e, string nome, Action acao, ToolTip dica)
        {
            Botao b = new Botao();
            b.Text = texto;
            b.Figura = f;
            b.Estilo = e;
            b.Font = Letras.Normal;
            b.Size = f == Figura.Nenhuma ? new Size(Medida.E(104), Medida.E(32)) : new Size(Medida.E(32), Medida.E(32));
            if (nome.Length > 0) { b.AccessibleName = nome; dica.SetToolTip(b, nome); }
            b.Click += delegate { acao(); };
            return b;
        }

        public void Mostrar(Item i, bool completo)
        {
            string detalhe;
            Situacao s = Residente.Atual.Vigia.Estado(i.Id, out detalhe);
            Alvo a = i.Tipo == Tipo.Loja ? new Alvo() : Alvo.Resolver(i);
            bool navegador = i.Tipo == Tipo.Arquivo && Alvo.Navegador(a.Exe), some = i.Tipo == Tipo.Arquivo && !File.Exists(Environment.ExpandEnvironmentVariables(i.Caminho));
            nome.Text = i.Nome;
            System.Text.RegularExpressions.Match site = System.Text.RegularExpressions.Regex.Match(navegador ? i.Parametros : "", "https?://[^\\s\"]+");
            caminho.Text = site.Success ? site.Value : (i.Tipo == Tipo.Loja ? "Aplicativo da Loja" : i.Caminho) + (i.Parametros.Length > 0 ? "  " + i.Parametros : "");
            quando.Valor = (int)i.Quando;
            permissao.Valor = i.Admin ? 1 : 0;
            permissao.Enabled = i.Tipo == Tipo.Arquivo;
            tela.Valor = (int)i.Tela;
            resumo.Text = i.Resumo;
            atalho.Visible = semAtalho = i.Atalho.Length == 0 && i.Quando == Quando.Manual;
            abrir.Text = s == Situacao.Aberto || s == Situacao.Escondido ? "Mostrar" : "Abrir agora";
            abrir.AccessibleName = abrir.Text + " " + i.Nome;
            estado.ForeColor = s == Situacao.Falhou ? Cores.Perigo : Cores.Marca;
            estado.Text = s == Situacao.Aberto ? "Aberto" : s == Situacao.Escondido ? "Na setinha do relógio" : s == Situacao.Abrindo ? "Abrindo…" : s == Situacao.Falhou ? "Não abriu: " + detalhe : "";
            aviso.Text = some ? "Não achei este arquivo. Ele foi movido, apagado ou está em outro computador."
                : i.Admin && navegador ? "Chrome e Edge não ficam como administrador: eles voltam sozinhos ao modo normal."
                : i.Admin && Alvo.PastaAberta(a.Exe) ? "Qualquer programa pode trocar este arquivo. Para abrir como administrador com segurança, guarde-o em Arquivos de Programas."
                : "";
            if (completo) figura.Image = Icones.De(i, Medida.E(32));
            Arrumar();
        }

        public int AlturaIdeal { get { return Medida.E(aviso.Text.Length > 0 ? 200 : 178); } }

        public void Arrumar()
        {
            int m = Medida.E(16), l = ClientSize.Width, y = Medida.E(14), h = Medida.E(32);
            marcador.SetBounds(m - Medida.E(4), y + Medida.E(5), Medida.E(24), Medida.E(24));
            figura.SetBounds(Medida.E(46), y + Medida.E(1), h, h);
            mais.Location = new Point(l - m - mais.Width + Medida.E(6), y);
            descer.Location = new Point(mais.Left - descer.Width, y);
            subir.Location = new Point(descer.Left - subir.Width, y);
            abrir.Location = new Point(subir.Left - abrir.Width - Medida.E(6), y);
            int x = Medida.E(90), larg = abrir.Left - x - Medida.E(12);
            int n = Math.Min(larg, Desenho.Largura(nome.Text, nome.Font) + 2);
            nome.SetBounds(x, y - Medida.E(2), n, Medida.E(20));
            estado.SetBounds(x + n + Medida.E(12), y - Medida.E(1), Math.Max(0, larg - n - Medida.E(12)), Medida.E(20));
            caminho.SetBounds(x, y + Medida.E(18), larg, Medida.E(17));
            int c = Medida.E(60);
            y = Medida.E(64);
            legendas[0].SetBounds(m, y, c - m, quando.Height);
            quando.Location = new Point(c, y);
            legendas[1].SetBounds(quando.Right + Medida.E(24), y, Medida.E(66), quando.Height);
            permissao.Location = new Point(legendas[1].Right + Medida.E(4), y);
            y += quando.Height + Medida.E(8);
            legendas[2].SetBounds(m, y, c - m, tela.Height);
            tela.Location = new Point(c, y);
            y += tela.Height + Medida.E(10);
            int fim = semAtalho ? l - m - atalho.Width : l - m;
            atalho.Location = new Point(fim, y);
            resumo.SetBounds(m, y, fim - m - Medida.E(8), Medida.E(20));
            aviso.SetBounds(m + Medida.E(20), y + Medida.E(22), l - 2 * m - Medida.E(20), Medida.E(20));
            aviso.Visible = aviso.Text.Length > 0;
            Invalidate();
        }

        protected override void OnResize(EventArgs e)
        {
            base.OnResize(e);
            if (legendas != null) Arrumar();
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.Clear(Cores.Fundo);
            Desenho.Caixa(e.Graphics, ClientRectangle, 9, Cores.Cartao, Marcado ? Cores.Marca : Cores.Linha);
            if (aviso.Text.Length > 0) Desenho.Icone(e.Graphics, Figura.Alerta, new Rectangle(Medida.E(16), aviso.Top + Medida.E(3), Medida.E(14), Medida.E(14)), Cores.Aviso);
        }

        protected override void OnPaintBackground(PaintEventArgs e) { }
    }

    class Rolagem : Panel
    {
        public Rolagem()
        {
            AutoScroll = true;
            BackColor = Cores.Fundo;
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint, true);
        }

        protected override Point ScrollToControl(Control c)
        {
            Control x = c;
            while (x != null && x.Parent != this) x = x.Parent;
            if (x == null || (x.Top >= 0 && x.Bottom <= ClientSize.Height)) return DisplayRectangle.Location;
            return base.ScrollToControl(x);
        }
    }

    class JanelaPrincipal : JanelaBase
    {
        readonly Dictionary<string, Cartao> cartoes = new Dictionary<string, Cartao>();
        readonly ToolTip dica = new ToolTip();
        Rolagem area;
        Rotulo titulo, sub, vazio, recado;
        Botao novo, site, desfazer, tudo;
        Ligacao voltar;
        List<Item> desfeitos;

        public JanelaPrincipal()
        {
            Text = "Arranque";
            StartPosition = FormStartPosition.Manual;
            int d = Nativo.Dpi(Handle);
            if (d > 0) Medida.Fator = d / 96f;
            Font = Letras.Normal;
            dica.InitialDelay = 500;
            Rectangle t = Screen.FromHandle(Handle).WorkingArea;
            MinimumSize = new Size(Math.Min(t.Width, Medida.E(820)), Math.Min(t.Height, Medida.E(420)));
            ClientSize = new Size(Math.Min(t.Width - Medida.E(40), Medida.E(880)), Math.Min(t.Height - Medida.E(60), Medida.E(690)));
            Location = new Point(t.X + (t.Width - Width) / 2, t.Y + (t.Height - Height) / 2);
            Montar();
        }

        void Montar()
        {
            SuspendLayout();
            Controls.Clear();
            cartoes.Clear();
            titulo = new Rotulo("Arranque", Letras.Titulo, Cores.Texto);
            sub = new Rotulo("O que abre neste computador, em que ordem e de que jeito.", Letras.Normal, Cores.Suave);
            novo = NovoBotao("Adicionar programa", Estilo.Principal, Adicionar);
            novo.Figura = Figura.Mais;
            novo.Size = novo.Ideal();
            site = NovoBotao("Adicionar site", Estilo.Secundario, AdicionarSite);
            area = new Rolagem();
            vazio = new Rotulo("Nenhum programa ainda.\r\nClique em Adicionar programa e escolha o primeiro que deve abrir com o Windows.", Letras.Normal, Cores.Suave);
            vazio.Quebrar = true;
            vazio.Alinhar = TextFormatFlags.HorizontalCenter;
            desfazer = NovoBotao("Desfazer selecionados", Estilo.Secundario, DesfazerSelecionados);
            tudo = NovoBotao("Desfazer tudo", Estilo.Perigo, DesfazerTudo);
            recado = new Rotulo("", Letras.Pequena, Cores.Suave);
            voltar = new Ligacao("Voltar atrás");
            voltar.Visible = false;
            voltar.Click += delegate { VoltarAtras(); };
            Controls.AddRange(new Control[] { titulo, sub, site, novo, area, desfazer, tudo, recado, voltar });
            area.Controls.Add(vazio);
            Carregar();
            ResumeLayout();
            Arrumar();
            Dizer(null);
        }

        void Carregar()
        {
            List<Item> l = Lista.Todos;
            foreach (string id in cartoes.Keys.Where(k => l.All(i => i.Id != k)).ToList())
            {
                area.Controls.Remove(cartoes[id]);
                cartoes[id].Dispose();
                cartoes.Remove(id);
            }
            foreach (Item i in l)
            {
                if (cartoes.ContainsKey(i.Id)) { cartoes[i.Id].Mostrar(i, true); continue; }
                Cartao c = new Cartao(i, this, dica);
                cartoes[i.Id] = c;
                area.Controls.Add(c);
            }
            for (int n = 0; n < l.Count; n++) cartoes[l[n].Id].TabIndex = n;
            vazio.Visible = l.Count == 0;
            tudo.Enabled = l.Count > 0;
            Contar();
            ArrumarCartoes();
        }

        void Arrumar()
        {
            if (area == null) return;
            int m = Medida.E(20), l = ClientSize.Width, a = ClientSize.Height, pe = Medida.E(60);
            titulo.SetBounds(m, Medida.E(14), Medida.E(300), Medida.E(32));
            novo.Location = new Point(l - m - novo.Width, Medida.E(24));
            site.Location = new Point(novo.Left - Medida.E(8) - site.Width, Medida.E(24));
            sub.SetBounds(m, Medida.E(46), Math.Max(10, site.Left - m - Medida.E(12)), Medida.E(20));
            area.SetBounds(0, Medida.E(80), l, Math.Max(10, a - Medida.E(80) - pe));
            desfazer.Location = new Point(m, a - pe + Medida.E(14));
            tudo.Location = new Point(desfazer.Right + Medida.E(4), desfazer.Top);
            voltar.Location = new Point(l - m - voltar.Width + Medida.E(4), desfazer.Top + (desfazer.Height - voltar.Height) / 2);
            int fim = voltar.Visible ? voltar.Left - Medida.E(4) : l - m, espaco = Math.Max(10, fim - tudo.Right - Medida.E(8)), texto = Math.Min(espaco, Desenho.Largura(recado.Text, recado.Font) + Medida.E(4));
            recado.SetBounds(fim - texto, desfazer.Top, texto, desfazer.Height);
            ArrumarCartoes();
            Invalidate();
        }

        void ArrumarCartoes()
        {
            if (area == null) return;
            int m = Medida.E(20), y = Medida.E(2), vao = Medida.E(12);
            List<Item> l = Lista.Todos;
            int total = l.Where(i => cartoes.ContainsKey(i.Id)).Sum(i => cartoes[i.Id].AlturaIdeal + vao) + y;
            int larg = area.Width - 2 * m - (total > area.Height ? Math.Max(0, SystemInformation.VerticalScrollBarWidth - Medida.E(8)) : 0);
            area.SuspendLayout();
            foreach (Item i in l)
            {
                Cartao c;
                if (!cartoes.TryGetValue(i.Id, out c)) continue;
                c.SetBounds(m, y + area.AutoScrollPosition.Y, larg, c.AlturaIdeal);
                y += c.Height + vao;
            }
            area.AutoScrollMinSize = new Size(0, l.Count == 0 ? 0 : y);
            vazio.SetBounds(m, Math.Max(m, area.Height / 2 - Medida.E(40)), Math.Max(10, area.Width - 2 * m), Medida.E(60));
            area.ResumeLayout();
        }

        protected override void OnResize(EventArgs e)
        {
            base.OnResize(e);
            Arrumar();
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            if (area == null) return;
            using (Pen p = new Pen(Cores.Linha)) e.Graphics.DrawLine(p, 0, area.Bottom, ClientSize.Width, area.Bottom);
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == 0x02E0)
            {
                Medida.Fator = (m.WParam.ToInt64() & 0xFFFF) / 96f;
                Nativo.RECT r = (Nativo.RECT)Marshal.PtrToStructure(m.LParam, typeof(Nativo.RECT));
                MinimumSize = new Size(Medida.E(820), Medida.E(420));
                Bounds = new Rectangle(r.Left, r.Top, r.Largura, r.Altura);
                Montar();
                m.Result = IntPtr.Zero;
                return;
            }
            base.WndProc(ref m);
        }

        public void Contar()
        {
            int n = cartoes.Values.Count(c => c.Marcado);
            desfazer.Enabled = n > 0;
            desfazer.Text = n > 0 ? "Desfazer selecionados (" + n + ")" : "Desfazer selecionados";
            desfazer.Size = desfazer.Ideal();
            tudo.Left = desfazer.Right + Medida.E(4);
            foreach (Cartao c in cartoes.Values) c.Invalidate();
        }

        void Dizer(string texto)
        {
            List<Item> l = Lista.Todos;
            int n = l.Count(i => i.Quando != Quando.Manual);
            recado.Text = texto ?? (n == 0 ? "Nenhum programa abre com o Windows." : n == 1 ? "1 programa abre com o Windows. Tudo salvo." : n + " programas abrem com o Windows. Tudo salvo.");
            voltar.Visible = texto != null && desfeitos != null;
            Arrumar();
        }

        public void Atualizar(string id)
        {
            Item i = Lista.Achar(id);
            Cartao c;
            if (i != null && cartoes.TryGetValue(id, out c)) c.Mostrar(i, false);
        }

        public void Trocar(string id, Action<Item> mudanca)
        {
            Residente.Atual.Trocar(id, mudanca);
            desfeitos = null;
            Atualizar(id);
            Dizer(null);
        }

        public void AbrirAgora(string id)
        {
            Item i = Lista.Achar(id);
            if (i != null) ThreadPool.QueueUserWorkItem(delegate { Residente.Atual.Vigia.Abrir(i, false, false); });
        }

        public void Mover(string id, int passo)
        {
            List<Item> l = Lista.Todos;
            int n = l.FindIndex(i => i.Id == id), p = n + passo;
            if (n < 0 || p < 0 || p >= l.Count) return;
            Item x = l[n];
            l.RemoveAt(n);
            l.Insert(p, x);
            Lista.Gravar(l);
            Carregar();
            area.ScrollControlIntoView(cartoes[id]);
        }

        void Incluir(Item i)
        {
            List<Item> l = Lista.Todos;
            l.Add(i);
            Lista.Gravar(l);
            Tarefas.Ajustar();
            desfeitos = null;
            Carregar();
            Dizer(null);
            area.ScrollControlIntoView(cartoes[i.Id]);
        }

        void Adicionar()
        {
            using (JanelaAdicionar j = new JanelaAdicionar()) if (j.ShowDialog(this) == DialogResult.OK && j.Escolhido != null) Incluir(j.Escolhido);
        }

        void AdicionarSite()
        {
            using (JanelaSite j = new JanelaSite()) if (j.ShowDialog(this) == DialogResult.OK && j.Escolhido != null) Incluir(j.Escolhido);
        }

        public void CriarAtalho(string id)
        {
            Item i = Lista.Achar(id);
            if (i == null) return;
            try
            {
                string arquivo = Instalador.CriarAtalho(i);
                Trocar(id, delegate (Item x) { x.Atalho = arquivo; });
                Dizer("Atalho \"" + Path.GetFileNameWithoutExtension(arquivo) + "\" criado na área de trabalho.");
            }
            catch (Exception e) { Caixa.Dizer(this, "Não consegui criar o atalho", e.Message); }
        }

        public void MenuDe(string id, Control perto)
        {
            Item i = Lista.Achar(id);
            if (i == null) return;
            ContextMenuStrip m = new ContextMenuStrip();
            m.Items.Add("Mudar o nome…", null, delegate
            {
                string n = Caixa.Pedir(this, "Nome do programa", "É o nome que aparece na lista, no atalho e no menu.", i.Nome, "Salvar");
                if (!string.IsNullOrEmpty(n)) Trocar(id, delegate (Item x) { x.Nome = n; });
            });
            if (i.Tipo == Tipo.Arquivo) m.Items.Add("Site ou parâmetros…", null, delegate
            {
                string n = Caixa.Pedir(this, "Site ou parâmetros", "Vai junto com o programa quando ele abre: o endereço de um site, o caminho de um arquivo ou uma opção do próprio programa.", i.Parametros, "Salvar");
                if (n != null) Trocar(id, delegate (Item x) { x.Parametros = n; });
            });
            if (i.Atalho.Length == 0) m.Items.Add("Criar atalho na área de trabalho", null, delegate { CriarAtalho(id); });
            else m.Items.Add("Apagar o atalho da área de trabalho", null, delegate
            {
                Instalador.ApagarAtalho(i);
                Trocar(id, delegate (Item x) { x.Atalho = ""; });
            });
            if (i.Tipo == Tipo.Arquivo) m.Items.Add("Abrir a pasta do programa", null, delegate { System.Diagnostics.Process.Start("explorer.exe", "/select,\"" + Environment.ExpandEnvironmentVariables(i.Caminho) + "\""); });
            m.Items.Add(new ToolStripSeparator());
            m.Items.Add("Desfazer este", null, delegate { Desfazer(new[] { id }); });
            m.Show(perto, new Point(0, perto.Height));
        }

        void DesfazerSelecionados()
        {
            string[] ids = cartoes.Values.Where(c => c.Marcado).Select(c => c.Id).ToArray();
            if (ids.Length > 0) Desfazer(ids);
        }

        void DesfazerTudo()
        {
            List<Item> l = Lista.Todos;
            if (l.Count == 0) return;
            string quais = l.Count == 1 ? "\"" + l[0].Nome + "\" para" : "Os " + l.Count + " programas da lista param";
            if (Caixa.Perguntar(this, "Desfazer tudo?", quais + " de abrir pelo Arranque e " + (l.Count == 1 ? "volta" : "voltam") + " a ser como antes. Nada é desinstalado, e os atalhos criados aqui são apagados.", "Desfazer tudo")) Desfazer(l.Select(i => i.Id).ToArray());
        }

        void Desfazer(string[] ids)
        {
            List<Item> antes = Lista.Todos;
            Residente.Atual.Desfazer(ids);
            desfeitos = antes;
            Carregar();
            Dizer(ids.Length == 1 ? "\"" + antes.First(i => i.Id == ids[0]).Nome + "\" desfeito." : ids.Length + " programas desfeitos.");
        }

        void VoltarAtras()
        {
            if (desfeitos == null) return;
            List<Item> l = desfeitos;
            foreach (Item i in l)
            {
                if (i.Atalho.Length == 0 || Atalhos.Nosso(i.Atalho, i.Id)) continue;
                try { i.Atalho = Instalador.CriarAtalho(i); }
                catch (Exception) { i.Atalho = ""; }
            }
            Lista.Gravar(l);
            Tarefas.Ajustar();
            desfeitos = null;
            Carregar();
            Dizer(null);
        }

        protected override void Dispose(bool sim)
        {
            if (sim) dica.Dispose();
            base.Dispose(sim);
        }
    }
}
