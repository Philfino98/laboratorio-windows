using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Windows.Forms;

namespace Arranque
{
    static class Medida
    {
        public static float Fator = 1f;
        public static int E(int v) { return (int)Math.Round(v * Fator); }
    }

    static class Cores
    {
        static bool Contraste { get { return SystemInformation.HighContrast; } }
        public static Color Fundo { get { return Contraste ? SystemColors.Control : Color.FromArgb(242, 245, 243); } }
        public static Color Cartao { get { return Contraste ? SystemColors.Window : Color.White; } }
        public static Color Linha { get { return Contraste ? SystemColors.WindowText : Color.FromArgb(214, 221, 217); } }
        public static Color Trilho { get { return Contraste ? SystemColors.Window : Color.FromArgb(236, 240, 238); } }
        public static Color Passando { get { return Contraste ? SystemColors.Control : Color.FromArgb(224, 230, 227); } }
        public static Color Texto { get { return Contraste ? SystemColors.WindowText : Color.FromArgb(22, 33, 28); } }
        public static Color Suave { get { return Contraste ? SystemColors.WindowText : Color.FromArgb(84, 98, 91); } }
        public static Color Marca { get { return Contraste ? SystemColors.Highlight : Color.FromArgb(14, 107, 75); } }
        public static Color MarcaForte { get { return Contraste ? SystemColors.Highlight : Color.FromArgb(9, 82, 57); } }
        public static Color MarcaClara { get { return Contraste ? SystemColors.Highlight : Color.FromArgb(220, 239, 230); } }
        public static Color SobreMarcaClara { get { return Contraste ? SystemColors.HighlightText : Color.FromArgb(9, 82, 57); } }
        public static Color SobreMarca { get { return Contraste ? SystemColors.HighlightText : Color.White; } }
        public static Color Perigo { get { return Contraste ? SystemColors.WindowText : Color.FromArgb(158, 38, 34); } }
        public static Color Aviso { get { return Contraste ? SystemColors.WindowText : Color.FromArgb(133, 84, 0); } }
        public static Color Apagado { get { return Contraste ? SystemColors.GrayText : Color.FromArgb(150, 160, 155); } }
    }

    static class Letras
    {
        static readonly Dictionary<string, Font> guardadas = new Dictionary<string, Font>();

        static Font Pegar(string familia, int px, FontStyle estilo)
        {
            string k = familia + px + estilo + Medida.Fator;
            Font f;
            if (!guardadas.TryGetValue(k, out f)) guardadas[k] = f = new Font(familia, Medida.E(px), estilo, GraphicsUnit.Pixel);
            return f;
        }

        public static Font Titulo { get { return Pegar("Segoe UI Semibold", 23, FontStyle.Regular); } }
        public static Font Nome { get { return Pegar("Segoe UI Semibold", 15, FontStyle.Regular); } }
        public static Font Forte { get { return Pegar("Segoe UI Semibold", 13, FontStyle.Regular); } }
        public static Font Normal { get { return Pegar("Segoe UI", 13, FontStyle.Regular); } }
        public static Font Pequena { get { return Pegar("Segoe UI", 12, FontStyle.Regular); } }
    }

    enum Figura { Nenhuma, Mais, Subir, Descer, Pontos, Certo, Alerta, Lupa }

    static class Desenho
    {
        public const TextFormatFlags Texto = TextFormatFlags.NoPrefix | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding;

        public static int Largura(string texto, Font fonte)
        {
            return texto.Length == 0 ? 0 : TextRenderer.MeasureText(texto, fonte, new Size(100000, 1000), TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine).Width + 1;
        }

        public static GraphicsPath Redondo(RectangleF r, float raio)
        {
            GraphicsPath p = new GraphicsPath();
            float d = Math.Min(raio * 2, Math.Min(r.Width, r.Height));
            if (d <= 0) { p.AddRectangle(r); return p; }
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }

        public static void Caixa(Graphics g, Rectangle r, int raio, Color fundo, Color borda)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            RectangleF f = new RectangleF(r.X + 0.5f, r.Y + 0.5f, r.Width - 1, r.Height - 1);
            using (GraphicsPath p = Redondo(f, Medida.E(raio)))
            {
                if (fundo.A > 0) using (SolidBrush b = new SolidBrush(fundo)) g.FillPath(b, p);
                if (borda.A > 0) using (Pen c = new Pen(borda)) g.DrawPath(c, p);
            }
            g.SmoothingMode = SmoothingMode.Default;
        }

        public static void Foco(Graphics g, Rectangle r, int raio)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            RectangleF f = new RectangleF(r.X + 1f, r.Y + 1f, r.Width - 2.5f, r.Height - 2.5f);
            using (GraphicsPath p = Redondo(f, Medida.E(raio)))
            using (Pen c = new Pen(Cores.Texto, Math.Max(1.5f, 1.5f * Medida.Fator))) g.DrawPath(c, p);
            g.SmoothingMode = SmoothingMode.Default;
        }

        public static void Icone(Graphics g, Figura f, Rectangle r, Color cor)
        {
            if (f == Figura.Nenhuma) return;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float s = Math.Min(r.Width, r.Height), x = r.X + (r.Width - s) / 2f, y = r.Y + (r.Height - s) / 2f;
            Func<float, float, PointF> p = delegate (float a, float b) { return new PointF(x + s * a, y + s * b); };
            using (Pen c = new Pen(cor, Math.Max(1.4f, s * 0.11f)))
            using (SolidBrush b = new SolidBrush(cor))
            {
                c.StartCap = c.EndCap = LineCap.Round;
                c.LineJoin = LineJoin.Round;
                if (f == Figura.Mais) { g.DrawLine(c, p(0.5f, 0.15f), p(0.5f, 0.85f)); g.DrawLine(c, p(0.15f, 0.5f), p(0.85f, 0.5f)); }
                else if (f == Figura.Subir) g.DrawLines(c, new[] { p(0.18f, 0.64f), p(0.5f, 0.32f), p(0.82f, 0.64f) });
                else if (f == Figura.Descer) g.DrawLines(c, new[] { p(0.18f, 0.36f), p(0.5f, 0.68f), p(0.82f, 0.36f) });
                else if (f == Figura.Certo) g.DrawLines(c, new[] { p(0.2f, 0.52f), p(0.42f, 0.74f), p(0.82f, 0.28f) });
                else if (f == Figura.Pontos) foreach (float a in new[] { 0.17f, 0.5f, 0.83f }) g.FillEllipse(b, x + s * a - s * 0.085f, y + s * 0.5f - s * 0.085f, s * 0.17f, s * 0.17f);
                else if (f == Figura.Lupa) { g.DrawEllipse(c, x + s * 0.14f, y + s * 0.14f, s * 0.52f, s * 0.52f); g.DrawLine(c, p(0.6f, 0.6f), p(0.86f, 0.86f)); }
                else if (f == Figura.Alerta)
                {
                    g.DrawPolygon(c, new[] { p(0.5f, 0.1f), p(0.94f, 0.88f), p(0.06f, 0.88f) });
                    g.DrawLine(c, p(0.5f, 0.4f), p(0.5f, 0.6f));
                    g.FillEllipse(b, x + s * 0.44f, y + s * 0.69f, s * 0.12f, s * 0.12f);
                }
            }
            g.SmoothingMode = SmoothingMode.Default;
        }
    }

    enum Estilo { Principal, Secundario, Discreto, Perigo }

    class Botao : Button
    {
        public Estilo Estilo = Estilo.Secundario;
        public Figura Figura = Figura.Nenhuma;
        bool sobre, apertado;

        public Botao()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            FlatStyle = FlatStyle.Flat;
            UseVisualStyleBackColor = false;
            Cursor = Cursors.Hand;
        }

        public Size Ideal()
        {
            int t = Desenho.Largura(Text, Font);
            int f = Figura == Figura.Nenhuma ? 0 : Medida.E(14) + (t > 0 ? Medida.E(8) : 0);
            return new Size(t + f + Medida.E(t > 0 ? 28 : 16), Medida.E(32));
        }

        protected override void OnMouseEnter(EventArgs e) { sobre = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { sobre = apertado = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { apertado = true; Invalidate(); base.OnMouseDown(e); }
        protected override void OnMouseUp(MouseEventArgs e) { apertado = false; Invalidate(); base.OnMouseUp(e); }
        protected override void OnEnabledChanged(EventArgs e) { Cursor = Enabled ? Cursors.Hand : Cursors.Default; Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(Parent == null ? Cores.Fundo : Parent.BackColor);
            Rectangle r = ClientRectangle;
            Color fundo, borda, texto;
            if (Estilo == Estilo.Principal)
            {
                fundo = !Enabled ? Cores.Passando : apertado ? Cores.MarcaForte : sobre ? Cores.MarcaForte : Cores.Marca;
                borda = Color.Transparent;
                texto = Enabled ? Cores.SobreMarca : Cores.Apagado;
            }
            else if (Estilo == Estilo.Secundario)
            {
                fundo = apertado && Enabled ? Cores.Passando : sobre && Enabled ? Cores.Trilho : Cores.Cartao;
                borda = Cores.Linha;
                texto = Enabled ? Cores.Texto : Cores.Apagado;
            }
            else
            {
                fundo = sobre && Enabled ? Cores.Passando : Color.Transparent;
                borda = Color.Transparent;
                texto = !Enabled ? Cores.Apagado : Estilo == Estilo.Perigo ? Cores.Perigo : Cores.Texto;
            }
            Desenho.Caixa(g, r, 6, fundo, borda);
            int lado = Medida.E(14), vao = Medida.E(8);
            int t = Desenho.Largura(Text, Font);
            int total = t + (Figura == Figura.Nenhuma ? 0 : lado + (t > 0 ? vao : 0));
            int x = r.X + Math.Max(Medida.E(6), (r.Width - total) / 2);
            if (Figura != Figura.Nenhuma)
            {
                Desenho.Icone(g, Figura, new Rectangle(x, r.Y + (r.Height - lado) / 2, lado, lado), texto);
                x += lado + vao;
            }
            if (t > 0) TextRenderer.DrawText(g, Text, Font, new Rectangle(x, r.Y, r.Right - x - Medida.E(4), r.Height - 1), texto, Desenho.Texto);
            if (Focused && ShowFocusCues) Desenho.Foco(g, r, 6);
        }
    }

    class Segmento : RadioButton
    {
        bool sobre;

        public Segmento()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            AutoSize = false;
            Cursor = Cursors.Hand;
        }

        protected override void OnMouseEnter(EventArgs e) { sobre = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { sobre = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnCheckedChanged(EventArgs e) { Invalidate(); base.OnCheckedChanged(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(Cores.Trilho);
            Rectangle r = ClientRectangle;
            if (Checked) Desenho.Caixa(g, r, 5, Cores.MarcaClara, Cores.Marca);
            else if (sobre && Enabled) Desenho.Caixa(g, r, 5, Cores.Passando, Color.Transparent);
            Color cor = !Enabled ? Cores.Apagado : Checked ? Cores.SobreMarcaClara : Cores.Texto;
            TextRenderer.DrawText(g, Text, Checked ? Letras.Forte : Letras.Normal, new Rectangle(r.X, r.Y, r.Width, r.Height - 1), cor, Desenho.Texto | TextFormatFlags.HorizontalCenter);
            if (Focused && ShowFocusCues) Desenho.Foco(g, r, 5);
        }
    }

    class Segmentos : Panel
    {
        readonly List<Segmento> partes = new List<Segmento>();
        bool calado;
        public event Action<int> Escolheu;

        public Segmentos(string nome, string[] textos, int[] larguras, string[] dicas, ToolTip dica)
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer, true);
            AccessibleName = nome;
            AccessibleRole = AccessibleRole.Grouping;
            int b = Medida.E(2), x = b, a = Medida.E(30);
            for (int i = 0; i < textos.Length; i++)
            {
                Segmento s = new Segmento();
                s.Text = textos[i];
                s.AccessibleName = nome + ": " + textos[i];
                s.SetBounds(x, b, Medida.E(larguras[i]), a - 2 * b);
                x += s.Width;
                int n = i;
                s.CheckedChanged += delegate { if (s.Checked && !calado && Escolheu != null) Escolheu(n); };
                dica.SetToolTip(s, dicas[i]);
                partes.Add(s);
                Controls.Add(s);
            }
            Size = new Size(x + b, a);
        }

        public int Valor
        {
            get { return partes.FindIndex(p => p.Checked); }
            set
            {
                calado = true;
                partes[value].Checked = true;
                calado = false;
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.Clear(Parent.BackColor);
            Desenho.Caixa(e.Graphics, ClientRectangle, 7, Cores.Trilho, SystemInformation.HighContrast ? Cores.Linha : Color.Transparent);
        }

        protected override void OnPaintBackground(PaintEventArgs e) { }
    }

    class Marcador : CheckBox
    {
        bool sobre;

        public Marcador()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            AutoSize = false;
            Cursor = Cursors.Hand;
        }

        protected override void OnMouseEnter(EventArgs e) { sobre = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { sobre = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnCheckedChanged(EventArgs e) { Invalidate(); base.OnCheckedChanged(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(Parent.BackColor);
            int l = Medida.E(18);
            Rectangle q = new Rectangle(Medida.E(2), (Height - l) / 2, l, l);
            Desenho.Caixa(g, q, 4, Checked ? Cores.Marca : sobre ? Cores.Trilho : Cores.Cartao, Checked ? Cores.Marca : Cores.Suave);
            if (Checked) Desenho.Icone(g, Figura.Certo, Rectangle.Inflate(q, -Medida.E(3), -Medida.E(3)), Cores.SobreMarca);
            if (Text.Length > 0) TextRenderer.DrawText(g, Text, Font, new Rectangle(q.Right + Medida.E(8), 0, Width - q.Right - Medida.E(8), Height - 1), Cores.Texto, Desenho.Texto);
            if (Focused && ShowFocusCues) Desenho.Foco(g, Rectangle.Inflate(q, Medida.E(3), Medida.E(3)), 6);
        }
    }

    class Rotulo : Control
    {
        public TextFormatFlags Alinhar = TextFormatFlags.Left;
        public bool Quebrar;

        public Rotulo(string texto, Font fonte, Color cor)
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            SetStyle(ControlStyles.Selectable, false);
            TabStop = false;
            Text = texto;
            Font = fonte;
            ForeColor = cor;
            AccessibleRole = AccessibleRole.StaticText;
        }

        TextFormatFlags Modo { get { return Quebrar ? TextFormatFlags.NoPrefix | TextFormatFlags.WordBreak | TextFormatFlags.NoPadding | Alinhar : Desenho.Texto | Alinhar; } }

        public int AlturaPara(int largura) { return TextRenderer.MeasureText(Text, Font, new Size(largura, 10000), Modo).Height + 2; }

        protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.Clear(Parent == null ? Cores.Fundo : Parent.BackColor);
            TextRenderer.DrawText(e.Graphics, Text, Font, ClientRectangle, ForeColor, Modo);
        }
    }

    class Ligacao : Button
    {
        bool sobre;

        public Ligacao(string texto)
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer, true);
            FlatStyle = FlatStyle.Flat;
            Text = texto;
            Font = Letras.Pequena;
            Cursor = Cursors.Hand;
            Medir();
        }

        public void Medir() { Size = new Size(Desenho.Largura(Text, Font) + Medida.E(8), Medida.E(20)); }

        protected override void OnMouseEnter(EventArgs e) { sobre = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { sobre = false; Invalidate(); base.OnMouseLeave(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(Parent.BackColor);
            Rectangle r = new Rectangle(Medida.E(4), 0, Width - Medida.E(8), Height);
            Color c = sobre ? Cores.MarcaForte : Cores.Marca;
            TextRenderer.DrawText(g, Text, Font, r, c, Desenho.Texto);
            using (Pen p = new Pen(c)) g.DrawLine(p, r.X, Height - Medida.E(3), r.Right, Height - Medida.E(3));
            if (Focused && ShowFocusCues) Desenho.Foco(g, ClientRectangle, 4);
        }
    }

    class JanelaBase : Form
    {
        public JanelaBase()
        {
            AutoScaleMode = AutoScaleMode.None;
            BackColor = Cores.Fundo;
            Font = Letras.Normal;
            Icon = Icones.Programa;
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint, true);
        }

        protected Botao NovoBotao(string texto, Estilo estilo, Action acao)
        {
            Botao b = new Botao();
            b.Text = texto;
            b.Font = estilo == Estilo.Principal ? Letras.Forte : Letras.Normal;
            b.Estilo = estilo;
            b.Size = b.Ideal();
            if (acao != null) b.Click += delegate { acao(); };
            return b;
        }

        protected void Dialogo(int largura, int altura, string titulo)
        {
            Text = titulo;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = MinimizeBox = false;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.CenterParent;
            BackColor = Cores.Cartao;
            ClientSize = new Size(Medida.E(largura), Math.Min(Medida.E(altura), Screen.FromPoint(Control.MousePosition).WorkingArea.Height - Medida.E(60)));
        }

        protected void Rodape(Botao principal, Botao cancelar)
        {
            int m = Medida.E(20), y = ClientSize.Height - m - principal.Height;
            principal.Location = new Point(ClientSize.Width - m - principal.Width, y);
            Controls.Add(principal);
            AcceptButton = principal;
            if (cancelar == null) return;
            cancelar.Location = new Point(principal.Left - Medida.E(8) - cancelar.Width, y);
            Controls.Add(cancelar);
            CancelButton = cancelar;
        }
    }

    class Caixa : JanelaBase
    {
        TextBox campo;

        Caixa(string titulo, string texto, string acao, bool perigo, bool cancela)
        {
            int m = Medida.E(20);
            Dialogo(440, 160, "Arranque");
            Rotulo t = new Rotulo(titulo, Letras.Nome, Cores.Texto);
            t.SetBounds(m, m, ClientSize.Width - 2 * m, Medida.E(22));
            Rotulo c = new Rotulo(texto, Letras.Normal, Cores.Suave);
            c.Quebrar = true;
            c.SetBounds(m, t.Bottom + Medida.E(8), ClientSize.Width - 2 * m, c.AlturaPara(ClientSize.Width - 2 * m));
            Controls.Add(t);
            Controls.Add(c);
            Botao p = NovoBotao(acao, Estilo.Principal, delegate { DialogResult = DialogResult.OK; });
            ClientSize = new Size(ClientSize.Width, c.Bottom + Medida.E(20) + p.Height + m);
            Rodape(p, cancela ? NovoBotao("Cancelar", Estilo.Secundario, delegate { DialogResult = DialogResult.Cancel; }) : null);
        }

        public static bool Perguntar(IWin32Window dono, string titulo, string texto, string acao)
        {
            using (Caixa c = new Caixa(titulo, texto, acao, false, true)) return c.ShowDialog(dono) == DialogResult.OK;
        }

        public static void Dizer(IWin32Window dono, string titulo, string texto)
        {
            using (Caixa c = new Caixa(titulo, texto, "Entendi", false, false))
            {
                if (dono == null) { c.StartPosition = FormStartPosition.CenterScreen; c.ShowInTaskbar = true; }
                c.ShowDialog(dono);
            }
        }

        public static string Pedir(IWin32Window dono, string titulo, string texto, string valor, string acao)
        {
            using (Caixa c = new Caixa(titulo, texto, acao, false, true))
            {
                int m = Medida.E(20), y = c.Controls[1].Bottom + Medida.E(10);
                c.campo = new TextBox();
                c.campo.Font = Letras.Normal;
                c.campo.Text = valor;
                c.campo.AccessibleName = titulo;
                c.campo.SetBounds(m, y, c.ClientSize.Width - 2 * m, Medida.E(26));
                c.Controls.Add(c.campo);
                int d = c.campo.Height + Medida.E(10);
                foreach (Control b in c.Controls) if (b is Botao) b.Top += d;
                c.ClientSize = new Size(c.ClientSize.Width, c.ClientSize.Height + d);
                c.campo.TabIndex = 0;
                c.Shown += delegate { c.campo.Focus(); c.campo.SelectAll(); };
                return c.ShowDialog(dono) == DialogResult.OK ? c.campo.Text.Trim() : null;
            }
        }
    }
}
