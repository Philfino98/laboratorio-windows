using System;
using System.IO;
using System.IO.Pipes;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Text;
using System.Threading;

namespace Arranque
{
    static class Canal
    {
        static string Nome { get { return "Arranque." + Sessao.Numero; } }

        public static string Pedir(string pedido, int espera)
        {
            try
            {
                using (NamedPipeClientStream c = new NamedPipeClientStream(".", Nome, PipeDirection.InOut, PipeOptions.None, TokenImpersonationLevel.Identification))
                {
                    c.Connect(espera);
                    Nativo.AllowSetForegroundWindow(-1);
                    byte[] b = Encoding.UTF8.GetBytes(pedido + "\n");
                    c.Write(b, 0, b.Length);
                    c.Flush();
                    using (StreamReader r = new StreamReader(c, Encoding.UTF8)) return r.ReadToEnd().Trim();
                }
            }
            catch (TimeoutException) { return null; }
            catch (IOException) { return null; }
            catch (UnauthorizedAccessException) { return null; }
        }

        public static void Escutar(Func<string, string> responder)
        {
            Thread t = new Thread(delegate () { Atender(responder); });
            t.IsBackground = true;
            t.Start();
        }

        static void Atender(Func<string, string> responder)
        {
            PipeSecurity s = new PipeSecurity();
            s.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.NetworkSid, null), PipeAccessRights.FullControl, AccessControlType.Deny));
            s.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.InteractiveSid, null), PipeAccessRights.ReadWrite, AccessControlType.Allow));
            s.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.BuiltinAdministratorsSid, null), PipeAccessRights.FullControl, AccessControlType.Allow));
            s.AddAccessRule(new PipeAccessRule(WindowsIdentity.GetCurrent().User, PipeAccessRights.FullControl, AccessControlType.Allow));
            while (true)
            {
                try
                {
                    NamedPipeServerStream p = new NamedPipeServerStream(Nome, PipeDirection.InOut, NamedPipeServerStream.MaxAllowedServerInstances, PipeTransmissionMode.Byte, PipeOptions.Asynchronous, 4096, 4096, s);
                    p.WaitForConnection();
                    ThreadPool.QueueUserWorkItem(delegate { Conversar(p, responder); });
                }
                catch (Exception e)
                {
                    Diario.Anotar("Canal: " + e.Message);
                    Thread.Sleep(1000);
                }
            }
        }

        static void Conversar(NamedPipeServerStream p, Func<string, string> responder)
        {
            using (p)
            {
                try
                {
                    byte[] b = new byte[1024];
                    int n = 0;
                    while (n < b.Length)
                    {
                        IAsyncResult a = p.BeginRead(b, n, b.Length - n, null, null);
                        if (!a.AsyncWaitHandle.WaitOne(3000)) return;
                        int k = p.EndRead(a);
                        if (k == 0) break;
                        n += k;
                        if (Array.IndexOf(b, (byte)10, 0, n) >= 0) break;
                    }
                    string pedido = Encoding.UTF8.GetString(b, 0, n).Trim();
                    byte[] r = Encoding.UTF8.GetBytes(responder(pedido) ?? "");
                    p.Write(r, 0, r.Length);
                    p.Flush();
                }
                catch (Exception e) { Diario.Anotar("Canal: " + e.Message); }
            }
        }
    }
}
