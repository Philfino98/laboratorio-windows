using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace Arranque
{
    enum Situacao { Fechado, Abrindo, Aberto, Escondido, Falhou }

    class JanelaVigiada
    {
        public IntPtr H;
        public int Nasceu, Desde, Tentativas, Proxima, Apertou;
        public long Estilo, Extra;
        public Nativo.RECT Antes, Tomada;
        public bool SemBorda, Pronta, Oculta, Certa, Segunda;
    }

    class Execucao
    {
        public Item Item;
        public string Exe = "", Identidade = "", Erro = "", Documento = "";
        public IntPtr Processo;
        public int Raiz, Comecou;
        public uint Prioridade;
        public bool ComoAdmin, Mostrado, SoPrimeira, Terminou, NoArranque, Preta, Preparando, Palpite;
        public HashSet<int> Pids = new HashSet<int>();
        public HashSet<IntPtr> Antes = new HashSet<IntPtr>();
        public Dictionary<IntPtr, JanelaVigiada> Janelas = new Dictionary<IntPtr, JanelaVigiada>();
        public int PrimeiraJanela;
        public ManualResetEvent TemJanela = new ManualResetEvent(false);
    }

    class Vigia
    {
        readonly Dictionary<string, Execucao> abertos = new Dictionary<string, Execucao>();
        readonly object trava = new object();
        readonly ManualResetEvent pronto = new ManualResetEvent(false);
        readonly List<IntPtr> ganchos = new List<IntPtr>();
        readonly Dictionary<IntPtr, int> vistas = new Dictionary<IntPtr, int>();
        Nativo.WinEventProc ouvinte;
        Control fila;
        System.Windows.Forms.Timer relogio;
        int ultimaVolta;

        public event Action<string> Mudou;

        public void Comecar()
        {
            Thread t = new Thread(Laco);
            t.SetApartmentState(ApartmentState.STA);
            t.IsBackground = true;
            t.Start();
            pronto.WaitOne();
        }

        void Laco()
        {
            Application.ThreadException += delegate (object s, ThreadExceptionEventArgs e) { Diario.Anotar("Erro ao cuidar das janelas: " + e.Exception); };
            fila = new Control();
            fila.CreateControl();
            IntPtr h = fila.Handle;
            ouvinte = Ouvir;
            ganchos.Add(Nativo.SetWinEventHook(Nativo.EVENT_OBJECT_DESTROY, Nativo.EVENT_OBJECT_SHOW, IntPtr.Zero, ouvinte, 0, 0, 2));
            ganchos.Add(Nativo.SetWinEventHook(Nativo.EVENT_SYSTEM_MINIMIZESTART, Nativo.EVENT_SYSTEM_MINIMIZESTART, IntPtr.Zero, ouvinte, 0, 0, 2));
            relogio = new System.Windows.Forms.Timer();
            relogio.Interval = 250;
            relogio.Tick += delegate { Volta(); };
            relogio.Start();
            pronto.Set();
            Application.Run(new ApplicationContext());
        }

        void NaFila(Action a)
        {
            try { fila.BeginInvoke(a); }
            catch (InvalidOperationException) { }
        }

        T Perguntar<T>(Func<T> f)
        {
            return (T)fila.Invoke(f);
        }

        void Avisar(Execucao e)
        {
            Action<string> f = Mudou;
            if (f != null) f(e.Item.Id);
        }

        public Situacao Estado(string id, out string detalhe)
        {
            detalhe = "";
            lock (trava)
            {
                Execucao e;
                if (!abertos.TryGetValue(id, out e)) return Situacao.Fechado;
                if (e.Erro.Length > 0) { detalhe = e.Erro; return Situacao.Falhou; }
                if (e.Terminou) return Situacao.Fechado;
                if (e.Janelas.Count == 0 && e.Preta && e.Item.Tela == Tela.Fundo && !e.Preparando) return Situacao.Escondido;
                if (e.Janelas.Count == 0) return Environment.TickCount - e.Comecou > 45000 ? Situacao.Aberto : Situacao.Abrindo;
                return e.Janelas.Values.All(j => j.Oculta) ? Situacao.Escondido : Situacao.Aberto;
            }
        }

        public Execucao Achar(string id)
        {
            lock (trava)
            {
                Execucao e;
                return abertos.TryGetValue(id, out e) ? e : null;
            }
        }

        public Execucao Abrir(Item item, bool prioridade, bool noArranque)
        {
            Execucao e = Achar(item.Id);
            if (e != null && !e.Terminou && e.Erro.Length == 0 && (e.Janelas.Count > 0 || Environment.TickCount - e.Comecou < 15000))
            {
                if (e.Janelas.Count > 0) Mostrar(item.Id);
                return e;
            }
            if (e != null) Largar(e);
            e = new Execucao();
            e.Preparando = true;
            e.Item = item.Copia();
            e.Comecou = Environment.TickCount;
            e.NoArranque = noArranque;
            e.Prioridade = prioridade ? Nativo.HIGH_PRIORITY_CLASS : Nativo.NORMAL_PRIORITY_CLASS;
            foreach (IntPtr h in Todas()) e.Antes.Add(h);
            lock (trava) abertos[item.Id] = e;
            Avisar(e);
            Aberto a = Abridor.Abrir(item, e.Prioridade);
            e.Exe = a.Exe;
            e.Identidade = a.Identidade;
            e.Erro = a.Erro;
            e.Raiz = a.Pid;
            e.Processo = a.Processo;
            e.ComoAdmin = a.ComoAdmin;
            e.Preta = a.Preta;
            e.SoPrimeira = item.Tipo == Tipo.Loja || Alvo.VariasJanelas(a.Exe);
            e.Documento = e.SoPrimeira ? a.Documento : "";
            if (a.Pid != 0) lock (trava) e.Pids.Add(a.Pid);
            e.Preparando = false;
            Diario.Anotar((noArranque ? "Arranque: " : "Pedido: ") + item.Nome + (e.Erro.Length > 0 ? " não abriu: " + e.Erro : " aberto, processo " + e.Raiz + (e.ComoAdmin ? ", administrador" : ", normal") + (prioridade ? ", prioridade alta" : "")));
            if (e.Erro.Length > 0) e.TemJanela.Set();
            else Nativo.PermitirFrente(a.Pid);
            Avisar(e);
            NaFila(Volta);
            return e;
        }

        static void Largar(Execucao e)
        {
            if (e.Processo == IntPtr.Zero) return;
            Nativo.CloseHandle(e.Processo);
            e.Processo = IntPtr.Zero;
        }

        public void Mostrar(string id)
        {
            NaFila(delegate
            {
                Execucao e = Achar(id);
                if (e == null) return;
                e.Mostrado = true;
                IntPtr alvo = IntPtr.Zero;
                foreach (JanelaVigiada j in e.Janelas.Values.ToList())
                {
                    if (!Nativo.IsWindow(j.H)) continue;
                    if (j.Oculta)
                    {
                        j.Oculta = false;
                        j.Pronta = true;
                        Nativo.ShowWindowAsync(j.H, Nativo.SW_SHOW);
                    }
                    if (Nativo.IsIconic(j.H)) Nativo.ShowWindowAsync(j.H, Nativo.SW_RESTORE);
                    alvo = j.H;
                }
                Nativo.TrazerParaFrente(alvo);
                Avisar(e);
            });
        }

        public void Esconder(string id)
        {
            NaFila(delegate
            {
                Execucao e = Achar(id);
                if (e == null) return;
                foreach (JanelaVigiada j in e.Janelas.Values) Ocultar(j);
                Avisar(e);
            });
        }

        public void Fechar(string id)
        {
            NaFila(delegate
            {
                Execucao e = Achar(id);
                if (e == null) return;
                foreach (JanelaVigiada j in e.Janelas.Values) Nativo.PostMessageW(j.H, Nativo.WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
            });
        }

        static void Ocultar(JanelaVigiada j)
        {
            if (j.SemBorda) Repor(j);
            j.Oculta = true;
            j.Pronta = true;
            Nativo.ShowWindowAsync(j.H, Nativo.SW_HIDE);
        }

        public void Aplicar(Item item)
        {
            NaFila(delegate
            {
                Execucao e = Achar(item.Id);
                if (e == null) return;
                bool outra = e.Item.Tela != item.Tela;
                e.Item = item.Copia();
                if (!outra || e.Terminou) return;
                e.Mostrado = item.Tela != Tela.Fundo;
                foreach (JanelaVigiada j in e.Janelas.Values.ToList())
                {
                    if (j.Segunda && item.Tela != Tela.Fundo) continue;
                    if (j.Oculta && item.Tela != Tela.Fundo)
                    {
                        j.Oculta = false;
                        Nativo.ShowWindowAsync(j.H, Nativo.SW_SHOW);
                    }
                    if (item.Tela != Tela.Full && j.SemBorda) Repor(j);
                    j.Pronta = j.Certa = false;
                    j.Tentativas = j.Apertou = 0;
                    j.Desde = Environment.TickCount;
                    j.Proxima = Environment.TickCount;
                }
                Volta();
                Avisar(e);
            });
        }

        public void Soltar(string id)
        {
            NaFila(delegate
            {
                Execucao e = Achar(id);
                if (e == null) return;
                Devolver(e);
                Largar(e);
                lock (trava) abertos.Remove(id);
                Avisar(e);
            });
        }

        public void SoltarTodos()
        {
            if (fila == null) return;
            try
            {
                Perguntar(delegate
                {
                    lock (trava) foreach (Execucao e in abertos.Values) Devolver(e);
                    return true;
                });
            }
            catch (InvalidOperationException) { }
        }

        static void Devolver(Execucao e)
        {
            foreach (JanelaVigiada j in e.Janelas.Values)
            {
                if (!Nativo.IsWindow(j.H)) continue;
                if (j.SemBorda) Repor(j);
                if (j.Oculta) { j.Oculta = false; Nativo.ShowWindowAsync(j.H, Nativo.SW_SHOW); }
            }
        }

        void Ouvir(IntPtr gancho, uint ev, IntPtr h, int objeto, int filho, uint thread, uint tempo)
        {
            if (h == IntPtr.Zero || objeto != 0 || filho != 0) return;
            try { Reagir(ev, h); }
            catch (Exception e) { Diario.Anotar("Erro ao cuidar das janelas: " + e); }
        }

        void Reagir(uint ev, IntPtr h)
        {
            if (ev == Nativo.EVENT_OBJECT_SHOW)
            {
                if ((Nativo.Estilo(h, Nativo.GWL_STYLE) & Nativo.WS_CHILD) != 0) return;
                Examinar(h);
            }
            else if (ev == Nativo.EVENT_OBJECT_DESTROY)
            {
                vistas.Remove(h);
                Execucao e = De(h);
                if (e != null)
                {
                    lock (trava) e.Janelas.Remove(h);
                    Avisar(e);
                }
            }
            else if (ev == Nativo.EVENT_SYSTEM_MINIMIZESTART)
            {
                Execucao e = De(h);
                if (e != null && e.Item.Tela == Tela.Fundo && e.Mostrado)
                {
                    Ocultar(e.Janelas[h]);
                    Avisar(e);
                }
            }
        }

        Execucao De(IntPtr h)
        {
            lock (trava) return abertos.Values.FirstOrDefault(e => e.Janelas.ContainsKey(h));
        }

        static List<IntPtr> Todas()
        {
            List<IntPtr> l = new List<IntPtr>();
            Nativo.EnumWindows(delegate (IntPtr h, IntPtr x) { l.Add(h); return true; }, IntPtr.Zero);
            return l;
        }

        static bool Principal(IntPtr h)
        {
            if (!Nativo.IsWindowVisible(h)) return false;
            long s = Nativo.Estilo(h, Nativo.GWL_STYLE), x = Nativo.Estilo(h, Nativo.GWL_EXSTYLE);
            if ((s & Nativo.WS_CHILD) != 0 || (x & Nativo.WS_EX_TOOLWINDOW) != 0) return false;
            Nativo.RECT r;
            IntPtr dono = Nativo.GetWindow(h, 4);
            if (dono != IntPtr.Zero && Nativo.IsWindowVisible(dono) && Nativo.GetWindowRect(dono, out r) && r.Largura > 1 && r.Altura > 1) return false;
            if (!Nativo.GetWindowRect(h, out r)) return false;
            if (!Nativo.IsIconic(h) && (r.Largura < 120 || r.Altura < 60)) return false;
            if (Nativo.Camuflada(h)) return false;
            return true;
        }

        static bool Ajustavel(IntPtr h)
        {
            return (Nativo.Estilo(h, Nativo.GWL_STYLE) & (Nativo.WS_MAXIMIZEBOX | Nativo.WS_THICKFRAME)) != 0;
        }

        static bool TemMoldura(IntPtr h)
        {
            return (Nativo.Estilo(h, Nativo.GWL_STYLE) & Nativo.WS_CAPTION) == Nativo.WS_CAPTION || Ajustavel(h);
        }

        void Examinar(IntPtr h)
        {
            List<Execucao> l;
            lock (trava)
            {
                if (abertos.Values.Any(e => e.Janelas.ContainsKey(h))) return;
                l = abertos.Values.Where(e => !e.Terminou && !e.Preparando && e.Erro.Length == 0 && !(e.SoPrimeira && e.PrimeiraJanela != 0 && !e.Palpite)).ToList();
            }
            if (l.Count == 0 || !Principal(h)) return;
            int pid;
            Nativo.GetWindowThreadProcessId(h, out pid);
            if (pid == 0) return;
            Dictionary<int, int> pais = null;
            foreach (Execucao e in l)
            {
                if (!Pertence(e, h, pid, ref pais)) continue;
                bool fundo = e.Item.Tela == Tela.Fundo && !e.Mostrado;
                if (!fundo && !TemMoldura(h)) return;
                if (e.SoPrimeira && !Ajustavel(h)) return;
                if (e.SoPrimeira && !Serve(e, l, h)) continue;
                JanelaVigiada j = new JanelaVigiada();
                j.H = h;
                j.Nasceu = j.Desde = j.Proxima = Environment.TickCount;
                lock (trava)
                {
                    e.Janelas[h] = j;
                    e.Pids.Add(pid);
                    if (e.PrimeiraJanela == 0) e.PrimeiraJanela = Environment.TickCount;
                }
                Diario.Anotar(e.Item.Nome + ": janela \"" + Nativo.Titulo(h) + "\" (" + Nativo.Classe(h) + ") em " + (Environment.TickCount - e.Comecou) + " ms");
                Cuidar(e, j);
                e.TemJanela.Set();
                Avisar(e);
                return;
            }
        }

        bool Serve(Execucao e, List<Execucao> l, IntPtr h)
        {
            string dona = Alvo.QuemTemAJanela(e.Exe);
            bool disputa = l.Any(o => o != e && o.Documento.Length > 0 && string.Equals(Alvo.QuemTemAJanela(o.Exe), dona, StringComparison.OrdinalIgnoreCase));
            if (e.Documento.Length == 0 && !disputa) return true;
            string t = Nativo.Titulo(h);
            if (e.Documento.Length > 0 && Tem(t, e.Documento)) { e.Palpite = false; return true; }
            if (e.Palpite) return false;
            int desde;
            if (!vistas.TryGetValue(h, out desde)) vistas[h] = desde = Environment.TickCount;
            if (e.Documento.Length == 0 && t.Length > 0 && !l.Any(o => Tem(t, o.Documento))) return true;
            if (Environment.TickCount - desde < 12000 || l.Any(o => o != e && Tem(t, o.Documento))) return false;
            e.Palpite = e.Documento.Length > 0;
            return true;
        }

        static bool Tem(string titulo, string documento)
        {
            return documento.Length > 0 && titulo.IndexOf(documento, StringComparison.OrdinalIgnoreCase) >= 0;
        }

        void AcharPreta(Execucao e, List<IntPtr> todas)
        {
            Dictionary<int, int> pais = null;
            foreach (IntPtr h in todas)
            {
                int pid;
                if (Nativo.Classe(h) != "ConsoleWindowClass") continue;
                Nativo.GetWindowThreadProcessId(h, out pid);
                if (!Pertence(e, h, pid, ref pais)) continue;
                JanelaVigiada j = new JanelaVigiada();
                j.H = h;
                j.Nasceu = j.Desde = Environment.TickCount;
                j.Pronta = j.Oculta = true;
                lock (trava)
                {
                    e.Janelas[h] = j;
                    e.Pids.Add(pid);
                    e.PrimeiraJanela = Environment.TickCount;
                }
                Diario.Anotar(e.Item.Nome + ": janela preta escondida desde o começo");
                e.TemJanela.Set();
                Avisar(e);
                return;
            }
        }

        static bool Pertence(Execucao e, IntPtr h, int pid, ref Dictionary<int, int> pais)
        {
            if (e.Identidade.Length > 0) return !e.Antes.Contains(h) && (string.Equals(Nativo.IdentidadeDaJanela(h), e.Identidade, StringComparison.OrdinalIgnoreCase) || string.Equals(Nativo.IdentidadeDoProcesso(pid), e.Identidade, StringComparison.OrdinalIgnoreCase));
            if (e.Pids.Contains(pid)) return true;
            if (pais == null) pais = Nativo.PaisDosProcessos();
            int p = pid;
            for (int i = 0; i < 12; i++)
            {
                int acima;
                if (!pais.TryGetValue(p, out acima) || acima == 0) break;
                if (e.Pids.Contains(acima) && (acima != e.Raiz || !pais.ContainsKey(acima) || Nativo.CriadoEm(acima) <= Nativo.CriadoEm(p))) return true;
                p = acima;
            }
            if ((e.PrimeiraJanela != 0 && !e.Palpite) || e.Exe.Length == 0 || e.Antes.Contains(h)) return false;
            return string.Equals(Nativo.CaminhoDoProcesso(pid), Alvo.QuemTemAJanela(e.Exe), StringComparison.OrdinalIgnoreCase);
        }

        void Volta()
        {
            int agora = Environment.TickCount;
            List<Execucao> l;
            lock (trava) l = abertos.Values.Where(e => !e.Terminou && !e.Preparando && e.Erro.Length == 0).ToList();
            foreach (Execucao e in l)
            {
                foreach (JanelaVigiada j in e.Janelas.Values.ToList())
                {
                    if (!Nativo.IsWindow(j.H)) { lock (trava) e.Janelas.Remove(j.H); Avisar(e); continue; }
                    if (j.Segunda && agora - j.Nasceu < 60000 && !TemOutra(e, j))
                    {
                        j.Segunda = j.Pronta = false;
                        j.Tentativas = 0;
                        j.Desde = j.Proxima = agora;
                    }
                    if (!j.Pronta && agora - j.Proxima >= 0) Cuidar(e, j);
                }
                if (e.Prioridade == Nativo.HIGH_PRIORITY_CLASS && e.NoArranque && ((e.PrimeiraJanela != 0 && agora - e.PrimeiraJanela > 20000) || agora - e.Comecou > 90000)) Acalmar(e);
            }
            bool novos = l.Any(e => e.PrimeiraJanela == 0 && agora - e.Comecou < 60000);
            if (agora - ultimaVolta < (novos ? 250 : 3000)) return;
            ultimaVolta = agora;
            if (l.Count == 0) return;
            foreach (JanelaVigiada j in l.SelectMany(e => e.Janelas.Values).Where(x => x.SemBorda && !x.Oculta && !Nativo.IsIconic(x.H)).ToList())
            {
                Nativo.RECT m = Nativo.Monitor(j.H).rcMonitor;
                if (m.Largura != j.Tomada.Largura || m.Altura != j.Tomada.Altura) TirarBorda(j);
            }
            List<IntPtr> todas = Todas();
            foreach (IntPtr h in todas) Examinar(h);
            foreach (Execucao e in l)
            {
                if (e.Janelas.Count > 0) continue;
                if (e.Preta && e.Item.Tela == Tela.Fundo && e.PrimeiraJanela == 0) AcharPreta(e, todas);
                if (e.PrimeiraJanela == 0 && agora - e.Comecou > 3000 && !Vive(e)) Adotar(e);
                if (e.Janelas.Count == 0 && agora - e.Comecou > (e.SoPrimeira && e.PrimeiraJanela == 0 ? 60000 : 20000) && !Vive(e))
                {
                    uint codigo;
                    e.Terminou = true;
                    Diario.Anotar(e.Item.Nome + ": fechou" + (e.Processo != IntPtr.Zero && Nativo.GetExitCodeProcess(e.Processo, out codigo) ? ", código " + unchecked((int)codigo) : ""));
                    e.TemJanela.Set();
                    Avisar(e);
                }
            }
        }

        static bool Vive(Execucao e)
        {
            if (e.Processo != IntPtr.Zero && Nativo.WaitForSingleObject(e.Processo, 0) == 258) return true;
            Dictionary<int, int> pais = Nativo.PaisDosProcessos();
            return pais.Any(p => p.Key != e.Raiz && (e.Pids.Contains(p.Key) || e.Pids.Contains(p.Value)));
        }

        void Adotar(Execucao e)
        {
            bool serveOutra = e.Documento.Length == 0 || Environment.TickCount - e.Comecou > 15000;
            foreach (IntPtr h in Todas().OrderBy(x => Tem(Nativo.Titulo(x), e.Documento) ? 0 : 1))
            {
                int pid;
                if (!Principal(h) || !Ajustavel(h)) continue;
                Nativo.GetWindowThreadProcessId(h, out pid);
                bool minha = e.Identidade.Length > 0 ? string.Equals(Nativo.IdentidadeDaJanela(h), e.Identidade, StringComparison.OrdinalIgnoreCase) : string.Equals(Nativo.CaminhoDoProcesso(pid), Alvo.QuemTemAJanela(e.Exe), StringComparison.OrdinalIgnoreCase);
                if (!minha || De(h) != null || !(serveOutra || Tem(Nativo.Titulo(h), e.Documento))) continue;
                JanelaVigiada j = new JanelaVigiada();
                j.H = h;
                j.Nasceu = j.Desde = j.Proxima = Environment.TickCount;
                lock (trava)
                {
                    e.Janelas[h] = j;
                    e.Pids.Add(pid);
                    e.PrimeiraJanela = Environment.TickCount;
                }
                Diario.Anotar(e.Item.Nome + ": já estava aberto, uso a janela \"" + Nativo.Titulo(h) + "\"");
                Cuidar(e, j);
                e.TemJanela.Set();
                Avisar(e);
                return;
            }
        }

        static void Acalmar(Execucao e)
        {
            e.Prioridade = Nativo.NORMAL_PRIORITY_CLASS;
            foreach (int pid in e.Pids.ToList())
            {
                IntPtr h = Nativo.OpenProcess(Nativo.PROCESS_SET_INFORMATION, false, pid);
                if (h == IntPtr.Zero) continue;
                Nativo.SetPriorityClass(h, Nativo.NORMAL_PRIORITY_CLASS);
                Nativo.CloseHandle(h);
            }
            Diario.Anotar(e.Item.Nome + ": já carregou, volta à prioridade normal");
        }

        void Cuidar(Execucao e, JanelaVigiada j)
        {
            int agora = Environment.TickCount, idade = agora - j.Desde;
            if (Nativo.IsHungAppWindow(j.H)) { j.Proxima = agora + 1000; return; }
            Tela t = e.Item.Tela;
            if (t == Tela.Fundo)
            {
                if (e.Mostrado) { j.Pronta = true; return; }
                Ocultar(j);
                return;
            }
            if (!j.SemBorda && !j.Certa && TemOutra(e, j))
            {
                j.Segunda = j.Pronta = idade > 2000;
                j.Proxima = agora + 250;
                return;
            }
            if (Nativo.IsIconic(j.H) && j.Tentativas == 0 && idade < 1500) { j.Proxima = agora + 250; return; }
            bool sair = t != Tela.Full && UsaF11(e, j.H) && Cobre(j.H);
            if (!sair && !Ajustavel(j.H) && !j.SemBorda)
            {
                j.Pronta = idade > 8000 || Cobre(j.H);
                j.Certa = true;
                j.Proxima = agora + 500;
                return;
            }
            bool certo = !sair && (t == Tela.Cheia ? Nativo.IsZoomed(j.H) : t == Tela.Janela ? !Nativo.IsZoomed(j.H) : Cobre(j.H));
            if (certo && !j.Certa && j.Apertou != 0) Diario.Anotar(e.Item.Nome + (t == Tela.Full ? ": tela inteira " : ": saiu da tela inteira ") + (agora - j.Apertou) + " ms depois do F11");
            j.Certa = certo;
            if (certo && idade > 6000 && (j.Apertou == 0 || agora - j.Apertou > 6000)) { j.Pronta = true; return; }
            if (certo) { j.Proxima = agora + 700; return; }
            if (j.Apertou != 0 && agora - j.Apertou < 5000 && (sair || t == Tela.Full)) { j.Proxima = agora + 250; return; }
            if (j.Tentativas >= 5) { j.Pronta = true; Diario.Anotar(e.Item.Nome + ": a janela não aceitou a tela escolhida"); return; }
            j.Tentativas++;
            if (sair || (t == Tela.Full && UsaF11(e, j.H) && j.Tentativas <= 3))
            {
                if (agora - j.Nasceu < 700 || !Nativo.Responde(j.H, 200)) { j.Tentativas--; j.Proxima = agora + 250; return; }
                bool peloTeclado = j.Tentativas > 1 || (Alvo.Navegador(e.Exe) && Nativo.GetForegroundWindow() != j.H);
                Diario.Anotar(e.Item.Nome + ": F11 na janela" + (peloTeclado ? ", pelo teclado" : ""));
                MandarF11(j.H, peloTeclado);
                j.Apertou = agora;
                j.Proxima = Environment.TickCount + 100;
                return;
            }
            if (t == Tela.Cheia) Nativo.ShowWindowAsync(j.H, Nativo.SW_SHOWMAXIMIZED);
            else if (t == Tela.Janela) Nativo.ShowWindowAsync(j.H, Nativo.SW_RESTORE);
            else TirarBorda(j);
            j.Proxima = agora + 700;
        }

        static bool TemOutra(Execucao e, JanelaVigiada j)
        {
            return e.Janelas.Values.Any(o => o != j && !o.Segunda && (o.SemBorda || o.Certa) && Ajustavel(o) && Nativo.IsWindowVisible(o.H));
        }

        static bool Ajustavel(JanelaVigiada j)
        {
            return j.SemBorda || Ajustavel(j.H);
        }

        static bool UsaF11(Execucao e, IntPtr h)
        {
            return Alvo.Navegador(e.Exe) || Nativo.Classe(h) == "ConsoleWindowClass";
        }

        static bool Cobre(IntPtr h)
        {
            Nativo.RECT r, m = Nativo.Monitor(h).rcMonitor;
            if (!Nativo.GetWindowRect(h, out r)) return false;
            long s = Nativo.Estilo(h, Nativo.GWL_STYLE);
            return r.Left <= m.Left + 2 && r.Top <= m.Top + 2 && r.Right >= m.Right - 2 && r.Bottom >= m.Bottom - 2 && (s & Nativo.WS_CAPTION) != Nativo.WS_CAPTION;
        }

        static void MandarF11(IntPtr h, bool peloTeclado)
        {
            if (peloTeclado)
            {
                IntPtr antes = Nativo.GetForegroundWindow();
                bool cobria = Cobre(h);
                Nativo.TrazerParaFrente(h);
                Thread.Sleep(80);
                if (Nativo.GetForegroundWindow() == h)
                {
                    Nativo.Tecla(0x7A);
                    for (int i = 0; i < 30 && Cobre(h) == cobria; i++) Thread.Sleep(50);
                    if (antes != h) Nativo.TrazerParaFrente(antes);
                    return;
                }
            }
            Nativo.PostMessageW(h, Nativo.WM_KEYDOWN, new IntPtr(0x7A), new IntPtr(0x00570001));
            Nativo.PostMessageW(h, Nativo.WM_KEYUP, new IntPtr(0x7A), new IntPtr(unchecked((int)0xC0570001)));
        }

        static void TirarBorda(JanelaVigiada j)
        {
            if (!j.SemBorda)
            {
                j.Estilo = Nativo.Estilo(j.H, Nativo.GWL_STYLE);
                j.Extra = Nativo.Estilo(j.H, Nativo.GWL_EXSTYLE);
                if (Nativo.IsZoomed(j.H))
                {
                    Nativo.ShowWindowAsync(j.H, Nativo.SW_RESTORE);
                    j.Tentativas--;
                    if (Environment.TickCount - j.Desde < 4000) return;
                    j.Tentativas++;
                }
                Nativo.GetWindowRect(j.H, out j.Antes);
                j.SemBorda = true;
            }
            Nativo.RECT m = j.Tomada = Nativo.Monitor(j.H).rcMonitor;
            Nativo.MudarEstilo(j.H, Nativo.GWL_STYLE, Nativo.Estilo(j.H, Nativo.GWL_STYLE) & ~(Nativo.WS_CAPTION | Nativo.WS_THICKFRAME));
            Nativo.MudarEstilo(j.H, Nativo.GWL_EXSTYLE, Nativo.Estilo(j.H, Nativo.GWL_EXSTYLE) & ~(Nativo.WS_EX_DLGMODALFRAME | Nativo.WS_EX_WINDOWEDGE | Nativo.WS_EX_CLIENTEDGE | Nativo.WS_EX_STATICEDGE));
            Nativo.SetWindowPos(j.H, IntPtr.Zero, m.Left, m.Top, m.Largura, m.Altura, Nativo.SWP_FRAMECHANGED | Nativo.SWP_NOOWNERZORDER | Nativo.SWP_ASYNCWINDOWPOS | Nativo.SWP_NOACTIVATE);
            Barra(j.H, true);
        }

        static void Repor(JanelaVigiada j)
        {
            j.SemBorda = false;
            long v = Nativo.Estilo(j.H, Nativo.GWL_STYLE) & Nativo.WS_VISIBLE;
            Nativo.MudarEstilo(j.H, Nativo.GWL_STYLE, (j.Estilo & ~Nativo.WS_VISIBLE) | v);
            Nativo.MudarEstilo(j.H, Nativo.GWL_EXSTYLE, j.Extra);
            Nativo.SetWindowPos(j.H, IntPtr.Zero, j.Antes.Left, j.Antes.Top, j.Antes.Largura, j.Antes.Altura, Nativo.SWP_FRAMECHANGED | Nativo.SWP_NOZORDER | Nativo.SWP_NOOWNERZORDER | Nativo.SWP_ASYNCWINDOWPOS | Nativo.SWP_NOACTIVATE);
            Barra(j.H, false);
        }

        static void Barra(IntPtr h, bool cheia)
        {
            try
            {
                object o = Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("56FDF344-FD6D-11D0-958A-006097C9A090"), true));
                Nativo.ITaskbarList2 t = (Nativo.ITaskbarList2)o;
                if (t.HrInit() == 0) t.MarkFullscreenWindow(h, cheia);
                Marshal.ReleaseComObject(o);
            }
            catch (Exception) { }
        }

        public bool Assentou(Execucao e)
        {
            if (e.Erro.Length > 0 || e.Terminou) return true;
            lock (trava) return e.Janelas.Count > 0 && e.Janelas.Values.All(j => j.Pronta || j.Certa);
        }

        public void PararDePiscar()
        {
            NaFila(delegate
            {
                List<IntPtr> l;
                lock (trava) l = abertos.Values.SelectMany(e => e.Janelas.Keys).ToList();
                foreach (IntPtr h in l) Nativo.PararDePiscar(h);
            });
        }

        public void Trazer(string id)
        {
            NaFila(delegate
            {
                Execucao e = Achar(id);
                if (e == null) return;
                JanelaVigiada j = e.Janelas.Values.FirstOrDefault(x => !x.Oculta && Nativo.IsWindow(x.H));
                if (j != null) Nativo.TrazerParaFrente(j.H);
            });
        }
    }
}
