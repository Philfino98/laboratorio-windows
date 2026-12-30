using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace Arranque
{
    static class Nativo
    {
        public const int GWL_STYLE = -16, GWL_EXSTYLE = -20;
        public const long WS_VISIBLE = 0x10000000L, WS_CAPTION = 0x00C00000L, WS_THICKFRAME = 0x00040000L, WS_MAXIMIZEBOX = 0x00010000L, WS_MINIMIZEBOX = 0x00020000L, WS_CHILD = 0x40000000L, WS_POPUP = 0x80000000L, WS_BORDER = 0x00800000L, WS_DLGFRAME = 0x00400000L, WS_DISABLED = 0x08000000L;
        public const long WS_EX_TOOLWINDOW = 0x80L, WS_EX_APPWINDOW = 0x40000L, WS_EX_DLGMODALFRAME = 0x1L, WS_EX_WINDOWEDGE = 0x100L, WS_EX_CLIENTEDGE = 0x200L, WS_EX_STATICEDGE = 0x20000L, WS_EX_NOACTIVATE = 0x08000000L;
        public const int SW_HIDE = 0, SW_SHOWNORMAL = 1, SW_SHOWMAXIMIZED = 3, SW_SHOW = 5, SW_SHOWMINNOACTIVE = 7, SW_RESTORE = 9;
        public const uint SWP_NOSIZE = 1, SWP_NOMOVE = 2, SWP_NOZORDER = 4, SWP_NOACTIVATE = 0x10, SWP_FRAMECHANGED = 0x20, SWP_SHOWWINDOW = 0x40, SWP_NOOWNERZORDER = 0x200, SWP_ASYNCWINDOWPOS = 0x4000;
        public const uint EVENT_SYSTEM_MINIMIZESTART = 0x16, EVENT_OBJECT_DESTROY = 0x8001, EVENT_OBJECT_SHOW = 0x8002, EVENT_OBJECT_HIDE = 0x8003;
        public const uint WM_KEYDOWN = 0x100, WM_KEYUP = 0x101, WM_CLOSE = 0x10;
        public const uint NORMAL_PRIORITY_CLASS = 0x20, HIGH_PRIORITY_CLASS = 0x80, CREATE_UNICODE_ENVIRONMENT = 0x400, CREATE_NEW_CONSOLE = 0x10;
        public const uint PROCESS_QUERY_LIMITED_INFORMATION = 0x1000, PROCESS_SET_INFORMATION = 0x200, SYNCHRONIZE = 0x100000;

        [StructLayout(LayoutKind.Sequential)]
        public struct RECT
        {
            public int Left, Top, Right, Bottom;
            public int Largura { get { return Right - Left; } }
            public int Altura { get { return Bottom - Top; } }
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct MONITORINFO
        {
            public int cbSize;
            public RECT rcMonitor, rcWork;
            public uint dwFlags;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct STARTUPINFO
        {
            public int cb;
            public string lpReserved, lpDesktop, lpTitle;
            public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
            public short wShowWindow, cbReserved2;
            public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct PROCESS_INFORMATION
        {
            public IntPtr hProcess, hThread;
            public int dwProcessId, dwThreadId;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct PROCESSENTRY32
        {
            public uint dwSize, cntUsage, th32ProcessID;
            public IntPtr th32DefaultHeapID;
            public uint th32ModuleID, cntThreads, th32ParentProcessID;
            public int pcPriClassBase;
            public uint dwFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
            public string szExeFile;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct SHFILEINFO
        {
            public IntPtr hIcon;
            public int iIcon;
            public uint dwAttributes;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
            public string szDisplayName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 80)]
            public string szTypeName;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct SHELLEXECUTEINFO
        {
            public int cbSize;
            public uint fMask;
            public IntPtr hwnd;
            public string lpVerb, lpFile, lpParameters, lpDirectory;
            public int nShow;
            public IntPtr hInstApp, lpIDList;
            public string lpClass;
            public IntPtr hkeyClass;
            public uint dwHotKey;
            public IntPtr hIcon, hProcess;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct NETRESOURCE
        {
            public int dwScope, dwType, dwDisplayType, dwUsage;
            public string lpLocalName, lpRemoteName, lpComment, lpProvider;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct KEYBDINPUT
        {
            public ushort wVk, wScan;
            public uint dwFlags, time;
            public IntPtr dwExtraInfo;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct MOUSEINPUT
        {
            public int dx, dy;
            public uint mouseData, dwFlags, time;
            public IntPtr dwExtraInfo;
        }

        [StructLayout(LayoutKind.Explicit)]
        public struct ENTRADA
        {
            [FieldOffset(0)]
            public MOUSEINPUT mi;
            [FieldOffset(0)]
            public KEYBDINPUT ki;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct INPUT
        {
            public uint type;
            public ENTRADA u;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct LASTINPUTINFO
        {
            public uint cbSize, dwTime;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct SIZE
        {
            public int cx, cy;
            public SIZE(int x, int y) { cx = x; cy = y; }
        }

        [StructLayout(LayoutKind.Sequential, Pack = 4)]
        public struct PROPERTYKEY
        {
            public Guid fmtid;
            public uint pid;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct PROPVARIANT
        {
            public ushort vt, r1, r2, r3;
            public IntPtr p, p2;
        }

        public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
        public delegate void WinEventProc(IntPtr hook, uint ev, IntPtr h, int objeto, int filho, uint thread, uint tempo);

        [DllImport("user32.dll")]
        public static extern bool EnumWindows(EnumWindowsProc f, IntPtr l);
        [DllImport("user32.dll")]
        public static extern bool IsWindow(IntPtr h);
        [DllImport("user32.dll")]
        public static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")]
        public static extern bool IsZoomed(IntPtr h);
        [DllImport("user32.dll")]
        public static extern bool IsIconic(IntPtr h);
        [DllImport("kernel32.dll")]
        public static extern bool GetExitCodeProcess(IntPtr h, out uint codigo);
        [StructLayout(LayoutKind.Sequential)]
        struct FLASHWINFO
        {
            public int cbSize;
            public IntPtr hwnd;
            public uint dwFlags, uCount, dwTimeout;
        }
        [DllImport("user32.dll")]
        static extern bool FlashWindowEx(ref FLASHWINFO f);
        [DllImport("user32.dll")]
        public static extern bool IsHungAppWindow(IntPtr h);
        [DllImport("user32.dll")]
        static extern IntPtr SendMessageTimeoutW(IntPtr h, uint m, IntPtr w, IntPtr l, uint opcoes, uint ms, out IntPtr r);
        [DllImport("user32.dll")]
        public static extern IntPtr GetWindow(IntPtr h, uint c);
        [DllImport("user32.dll")]
        public static extern IntPtr GetAncestor(IntPtr h, uint f);
        [DllImport("user32.dll")]
        public static extern bool GetWindowRect(IntPtr h, out RECT r);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern int InternalGetWindowText(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll")]
        public static extern uint GetWindowThreadProcessId(IntPtr h, out int pid);
        [DllImport("user32.dll")]
        public static extern bool ShowWindowAsync(IntPtr h, int c);
        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool SetWindowPos(IntPtr h, IntPtr depois, int x, int y, int w, int a, uint f);
        [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
        static extern IntPtr GetLong64(IntPtr h, int i);
        [DllImport("user32.dll", EntryPoint = "GetWindowLongW")]
        static extern int GetLong32(IntPtr h, int i);
        [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")]
        static extern IntPtr SetLong64(IntPtr h, int i, IntPtr v);
        [DllImport("user32.dll", EntryPoint = "SetWindowLongW")]
        static extern int SetLong32(IntPtr h, int i, int v);
        [DllImport("user32.dll")]
        public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")]
        public static extern bool SetForegroundWindow(IntPtr h);
        [DllImport("user32.dll")]
        public static extern bool AllowSetForegroundWindow(int pid);
        [DllImport("user32.dll")]
        public static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern bool GetMonitorInfoW(IntPtr m, ref MONITORINFO i);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern IntPtr FindWindowW(string classe, string titulo);
        [DllImport("user32.dll")]
        public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
        [DllImport("user32.dll")]
        public static extern uint SendInput(uint n, INPUT[] i, int t);
        [DllImport("user32.dll")]
        public static extern IntPtr SetWinEventHook(uint min, uint max, IntPtr mod, WinEventProc f, uint pid, uint thread, uint flags);
        [DllImport("user32.dll")]
        public static extern bool UnhookWinEvent(IntPtr h);
        [DllImport("user32.dll")]
        public static extern bool GetLastInputInfo(ref LASTINPUTINFO i);
        [DllImport("user32.dll")]
        public static extern bool DestroyIcon(IntPtr h);
        [DllImport("user32.dll")]
        static extern uint GetDpiForWindow(IntPtr h);
        [DllImport("user32.dll")]
        public static extern int GetWindowTextLengthW(IntPtr h);
        [DllImport("gdi32.dll")]
        public static extern bool DeleteObject(IntPtr h);
        [DllImport("dwmapi.dll")]
        static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int n);

        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        public static extern bool CreateProcessW(string app, StringBuilder linha, IntPtr pa, IntPtr ta, bool herda, uint flags, IntPtr env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
        [DllImport("kernel32.dll", SetLastError = true)]
        public static extern IntPtr OpenProcess(uint acesso, bool herda, int pid);
        [DllImport("kernel32.dll")]
        public static extern bool CloseHandle(IntPtr h);
        [DllImport("kernel32.dll")]
        public static extern uint WaitForSingleObject(IntPtr h, uint ms);
        [DllImport("kernel32.dll")]
        public static extern bool SetPriorityClass(IntPtr h, uint c);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern bool QueryFullProcessImageNameW(IntPtr h, uint f, StringBuilder s, ref int n);
        [DllImport("kernel32.dll")]
        static extern bool GetProcessTimes(IntPtr h, out long criado, out long saiu, out long nucleo, out long usuario);
        [DllImport("kernel32.dll")]
        static extern IntPtr CreateToolhelp32Snapshot(uint f, uint pid);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern bool Process32FirstW(IntPtr h, ref PROCESSENTRY32 e);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern bool Process32NextW(IntPtr h, ref PROCESSENTRY32 e);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern int GetApplicationUserModelId(IntPtr h, ref uint n, StringBuilder s);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        public static extern bool MoveFileExW(string de, string para, uint f);
        [DllImport("kernel32.dll")]
        public static extern bool ProcessIdToSessionId(int pid, out int sessao);

        [DllImport("advapi32.dll", SetLastError = true)]
        public static extern bool OpenProcessToken(IntPtr p, uint acesso, out IntPtr t);
        [DllImport("advapi32.dll", SetLastError = true)]
        public static extern bool DuplicateTokenEx(IntPtr t, uint acesso, IntPtr at, int nivel, int tipo, out IntPtr novo);
        [DllImport("advapi32.dll", SetLastError = true)]
        public static extern bool GetTokenInformation(IntPtr t, int classe, IntPtr dados, int n, out int voltou);
        [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        public static extern bool CreateProcessWithTokenW(IntPtr t, uint logon, string app, StringBuilder linha, uint flags, IntPtr env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
        [DllImport("userenv.dll", SetLastError = true)]
        public static extern bool CreateEnvironmentBlock(out IntPtr env, IntPtr t, bool herda);
        [DllImport("userenv.dll")]
        public static extern bool DestroyEnvironmentBlock(IntPtr env);

        [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
        public static extern IntPtr SHGetFileInfoW(string p, uint a, ref SHFILEINFO i, int n, uint f);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        public static extern bool ShellExecuteExW(ref SHELLEXECUTEINFO i);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
        public static extern int SHCreateItemFromParsingName(string p, IntPtr bc, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out object o);
        [DllImport("shell32.dll")]
        static extern int SHGetPropertyStoreForWindow(IntPtr h, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IPropertyStore s);
        [DllImport("ole32.dll")]
        static extern int PropVariantClear(ref PROPVARIANT v);
        [DllImport("shlwapi.dll", CharSet = CharSet.Unicode)]
        static extern int AssocQueryStringW(uint f, int tipo, string assoc, string extra, StringBuilder s, ref uint n);
        [DllImport("mpr.dll", CharSet = CharSet.Unicode)]
        public static extern int WNetAddConnection2W(ref NETRESOURCE r, string senha, string usuario, uint f);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        static extern uint MsiGetShortcutTargetW(string atalho, StringBuilder produto, StringBuilder recurso, StringBuilder componente);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        static extern int MsiGetComponentPathW(string produto, string componente, StringBuilder caminho, ref uint n);

        [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IPropertyStore
        {
            [PreserveSig]
            int GetCount(out uint n);
            [PreserveSig]
            int GetAt(uint i, out PROPERTYKEY k);
            [PreserveSig]
            int GetValue(ref PROPERTYKEY k, out PROPVARIANT v);
            [PreserveSig]
            int SetValue(ref PROPERTYKEY k, ref PROPVARIANT v);
            [PreserveSig]
            int Commit();
        }

        [ComImport, Guid("BCC18B79-BA16-442F-80C4-8A59C30C463B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        public interface IShellItemImageFactory
        {
            [PreserveSig]
            int GetImage(SIZE t, int f, out IntPtr bmp);
        }

        [ComImport, Guid("602D4995-B13A-429B-A66E-1935E44F4317"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        public interface ITaskbarList2
        {
            [PreserveSig]
            int HrInit();
            [PreserveSig]
            int AddTab(IntPtr h);
            [PreserveSig]
            int DeleteTab(IntPtr h);
            [PreserveSig]
            int ActivateTab(IntPtr h);
            [PreserveSig]
            int SetActiveAlt(IntPtr h);
            [PreserveSig]
            int MarkFullscreenWindow(IntPtr h, [MarshalAs(UnmanagedType.Bool)] bool f);
        }

        public static long Estilo(IntPtr h, int i)
        {
            return IntPtr.Size == 8 ? GetLong64(h, i).ToInt64() : (long)(uint)GetLong32(h, i);
        }

        public static void MudarEstilo(IntPtr h, int i, long v)
        {
            if (IntPtr.Size == 8) SetLong64(h, i, new IntPtr(v)); else SetLong32(h, i, unchecked((int)v));
        }

        public static string Classe(IntPtr h)
        {
            StringBuilder s = new StringBuilder(260);
            GetClassNameW(h, s, s.Capacity);
            return s.ToString();
        }

        public static string Titulo(IntPtr h)
        {
            StringBuilder s = new StringBuilder(512);
            InternalGetWindowText(h, s, s.Capacity);
            return s.ToString();
        }

        public static bool Camuflada(IntPtr h)
        {
            int v;
            try { return DwmGetWindowAttribute(h, 14, out v, 4) == 0 && v != 0; } catch (DllNotFoundException) { return false; } catch (EntryPointNotFoundException) { return false; }
        }

        public static int Dpi(IntPtr h)
        {
            try { int d = (int)GetDpiForWindow(h); return d > 0 ? d : 96; } catch (EntryPointNotFoundException) { return 0; }
        }

        public static MONITORINFO Monitor(IntPtr h)
        {
            MONITORINFO i = new MONITORINFO();
            i.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
            GetMonitorInfoW(MonitorFromWindow(h, 2), ref i);
            return i;
        }

        public static string CaminhoDoProcesso(int pid)
        {
            IntPtr h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
            if (h == IntPtr.Zero) return "";
            try
            {
                StringBuilder s = new StringBuilder(1024);
                int n = s.Capacity;
                return QueryFullProcessImageNameW(h, 0, s, ref n) ? s.ToString() : "";
            }
            finally { CloseHandle(h); }
        }

        public static long CriadoEm(int pid)
        {
            IntPtr h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
            if (h == IntPtr.Zero) return 0;
            long c, a, b, d;
            bool ok = GetProcessTimes(h, out c, out a, out b, out d);
            CloseHandle(h);
            return ok ? c : 0;
        }

        public static Dictionary<int, int> PaisDosProcessos()
        {
            Dictionary<int, int> r = new Dictionary<int, int>();
            IntPtr s = CreateToolhelp32Snapshot(2, 0);
            if (s == new IntPtr(-1)) return r;
            PROCESSENTRY32 e = new PROCESSENTRY32();
            e.dwSize = (uint)Marshal.SizeOf(typeof(PROCESSENTRY32));
            if (Process32FirstW(s, ref e))
            {
                do { r[(int)e.th32ProcessID] = (int)e.th32ParentProcessID; } while (Process32NextW(s, ref e));
            }
            CloseHandle(s);
            return r;
        }

        public static string IdentidadeDoProcesso(int pid)
        {
            IntPtr h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
            if (h == IntPtr.Zero) return "";
            try
            {
                uint n = 512;
                StringBuilder s = new StringBuilder(512);
                return GetApplicationUserModelId(h, ref n, s) == 0 ? s.ToString() : "";
            }
            catch (EntryPointNotFoundException) { return ""; }
            finally { CloseHandle(h); }
        }

        public static string IdentidadeDaJanela(IntPtr h)
        {
            try
            {
                Guid iid = typeof(IPropertyStore).GUID;
                IPropertyStore s;
                if (SHGetPropertyStoreForWindow(h, ref iid, out s) != 0 || s == null) return "";
                PROPERTYKEY k = new PROPERTYKEY();
                k.fmtid = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3");
                k.pid = 5;
                PROPVARIANT v;
                string r = "";
                if (s.GetValue(ref k, out v) == 0)
                {
                    if (v.vt == 31 && v.p != IntPtr.Zero) r = Marshal.PtrToStringUni(v.p);
                    PropVariantClear(ref v);
                }
                Marshal.ReleaseComObject(s);
                return r;
            }
            catch (Exception) { return ""; }
        }

        public static string Associacao(string extensao, int tipo)
        {
            uint n = 2048;
            StringBuilder s = new StringBuilder((int)n);
            return AssocQueryStringW(0, tipo, extensao, "open", s, ref n) == 0 ? s.ToString() : "";
        }

        public static string AlvoDoInstalador(string atalho)
        {
            try
            {
                StringBuilder p = new StringBuilder(39), r = new StringBuilder(39), c = new StringBuilder(39);
                if (MsiGetShortcutTargetW(atalho, p, r, c) != 0) return "";
                uint n = 1024;
                StringBuilder s = new StringBuilder((int)n);
                return MsiGetComponentPathW(p.ToString(), c.ToString(), s, ref n) == 3 ? s.ToString() : "";
            }
            catch (DllNotFoundException) { return ""; }
            catch (EntryPointNotFoundException) { return ""; }
        }

        public static void Tecla(ushort vk)
        {
            INPUT[] i = new INPUT[2];
            i[0].type = 1;
            i[0].u.ki.wVk = vk;
            i[1].type = 1;
            i[1].u.ki.wVk = vk;
            i[1].u.ki.dwFlags = 2;
            SendInput(2, i, Marshal.SizeOf(typeof(INPUT)));
            EntradaNossa = UltimaEntrada();
        }

        public static void PararDePiscar(IntPtr h)
        {
            FLASHWINFO f = new FLASHWINFO();
            f.cbSize = Marshal.SizeOf(typeof(FLASHWINFO));
            f.hwnd = h;
            FlashWindowEx(ref f);
        }

        public static bool Responde(IntPtr h, uint ms)
        {
            IntPtr r;
            return SendMessageTimeoutW(h, 0, IntPtr.Zero, IntPtr.Zero, 2, ms, out r) != IntPtr.Zero;
        }

        public static void TrazerParaFrente(IntPtr h)
        {
            if (h == IntPtr.Zero || GetForegroundWindow() == h) return;
            INPUT[] i = new INPUT[1];
            SendInput(1, i, Marshal.SizeOf(typeof(INPUT)));
            SetForegroundWindow(h);
            EntradaNossa = UltimaEntrada();
        }

        public static uint EntradaNossa;

        public static void PermitirFrente(int pid)
        {
            INPUT[] i = new INPUT[1];
            SendInput(1, i, Marshal.SizeOf(typeof(INPUT)));
            AllowSetForegroundWindow(pid == 0 ? -1 : pid);
            EntradaNossa = UltimaEntrada();
        }

        public static uint UltimaEntrada()
        {
            LASTINPUTINFO i = new LASTINPUTINFO();
            i.cbSize = (uint)Marshal.SizeOf(typeof(LASTINPUTINFO));
            return GetLastInputInfo(ref i) ? i.dwTime : 0;
        }
    }
}
