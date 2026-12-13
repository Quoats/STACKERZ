// KeyboardHelper: tells the game which keyboard or mouse each press came from, so every keyboard can be
// its own player. Windows and Godot merge them all into one; Raw Input is the one place that still
// says which device it was. No drivers, no installs. The game starts this when "Separate keyboards" is on.
//
// It only ever passes presses on while the game's own window is in front, only to this PC
// (127.0.0.1:47201), and keeps nothing: type somewhere else and it hears nothing it acts on.
//
// Build (tools/wiimote_helper/build.py does it): the C# compiler that ships with Windows,
//   csc /target:winexe  /out:keyboard_helper.exe KeyboardHelper.cs                (quiet: the game starts this)
//   csc /target:exe /define:TESTCONSOLE /out:keyboard_test.exe KeyboardHelper.cs  (prints what it sees)
// C# 5: this is built with the compiler Windows has, so no newer syntax.
//
// One "board" is one physical thing, found by Windows' container id: a keyboard and the touchpad in the same
// box are one board, and two identical keyboards are two.
//
// Packets to the game (little endian). The state packet is always everything, so a lost one costs nothing:
//   'K','B','1'  3 board number  4 flags: 1 has keys, 2 has a mouse  5..6 mouse buttons (bit = Godot's button index)
//                7 how many keys  8.. each key held, u16: scancode | 0x100 if it has the E0 prefix
//   'K','B','N'  3 board number  4 id length  then the id (ASCII)  then the name length and the name (UTF-8)

using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

static class KeyboardHelper
{
    const int PORT = 47201;
    const int BEAT_MS = 400;
    const int LOOK_EVERY = 5;      // heartbeats between looks at what's plugged in (and the names sent again)
    const int MAX_KEYS = 32;
    const int MAX_BOARDS = 32;
    const string INJECTED = "virtual";    // keys from software (Windows' on-screen keyboard...) have no device
    const string NO_CONTAINER = "{00000000-0000-0000-ffff-ffffffffffff}";

    static UdpClient Udp = new UdpClient();
    static IPEndPoint Game = new IPEndPoint(IPAddress.Loopback, PORT);
    static uint Parent;
    static bool InFront;
    static int Beats;
    static Dictionary<IntPtr, Board> ByHandle = new Dictionary<IntPtr, Board>();
    static List<Board> Boards = new List<Board>();

    class Board
    {
        public int Number;
        public string Id;
        public string Name = "";
        public bool Keys, Mouse, Here = true;
        public HashSet<int> Held = new HashSet<int>();
        public int Buttons;
    }

    [STAThread]
    static int Main(string[] args)
    {
        for (int i = 0; i + 1 < args.Length; i++)
        {
            if (args[i] == "--parent") uint.TryParse(args[i + 1], out Parent);
            if (args[i] == "--port") Game = new IPEndPoint(IPAddress.Loopback, int.Parse(args[i + 1]));
        }
#if TESTCONSOLE
        Console.WriteLine("Keyboard test. Press keys and click on each keyboard and mouse (Ctrl+C to stop).");
#else
        if (Parent == 0) return 0;    // only ever run for the game
#endif
        if (Parent != 0)
        {
            Thread watch = new Thread(delegate ()
            {
                try { System.Diagnostics.Process.GetProcessById((int)Parent).WaitForExit(); } catch { }
                Environment.Exit(0);
            });
            watch.IsBackground = true;
            watch.Start();
        }
        bool fresh;
        using (new Mutex(true, "StackerzKeyboardHelper", out fresh))
        {
            if (!fresh) return 0;
            Sink sink = new Sink();
            Look();
            System.Windows.Forms.Timer beat = new System.Windows.Forms.Timer();
            beat.Interval = BEAT_MS;
            beat.Tick += delegate (object s, EventArgs e) { Beat(); };
            beat.Start();
            Application.Run();
            GC.KeepAlive(sink);
        }
        return 0;
    }

    static void Log(string s)
    {
#if TESTCONSOLE
        Console.WriteLine(s);
#endif
    }

    static bool GameInFront()
    {
#if TESTCONSOLE
        return true;
#else
        uint pid;
        GetWindowThreadProcessId(GetForegroundWindow(), out pid);
        return pid == Parent;
#endif
    }

    // Away from the game nothing is held: a key let go while another window has it would stick.
    static void CheckFront()
    {
        bool now = GameInFront();
        if (now == InFront) return;
        InFront = now;
        if (now) return;
        foreach (Board b in Boards)
        {
            b.Held.Clear();
            b.Buttons = 0;
            SendState(b);
        }
    }

    static void Beat()
    {
        CheckFront();
        Beats++;
        if (Beats % LOOK_EVERY == 0) Look();
        foreach (Board b in Boards)
        {
            if (!b.Here) continue;
            if (Beats % LOOK_EVERY == 0) SendName(b);
            SendState(b);
        }
    }

    // ---- what's plugged in ----------------------------------------------------------------

    static void Look()
    {
        uint count = 0;
        int size = Marshal.SizeOf(typeof(RAWINPUTDEVICELIST));
        GetRawInputDeviceList(null, ref count, size);
        RAWINPUTDEVICELIST[] list = new RAWINPUTDEVICELIST[count + 8];
        uint room = (uint)list.Length;
        int got = GetRawInputDeviceList(list, ref room, size);
        if (got < 0) return;
        foreach (Board b in Boards) b.Here = b.Id == INJECTED;
        for (int i = 0; i < got; i++)
        {
            if (list[i].type == RIM_TYPEHID) continue;
            Board b = BoardOf(list[i].device);
            if (b == null) continue;
            b.Here = true;
            if (list[i].type == RIM_TYPEKEYBOARD) b.Keys = true;
            else b.Mouse = true;
        }
        foreach (Board b in Boards)
        {
            if (!b.Here && (b.Held.Count > 0 || b.Buttons != 0)) { b.Held.Clear(); b.Buttons = 0; }
        }
    }

    static Board BoardOf(IntPtr device)
    {
        Board b;
        if (ByHandle.TryGetValue(device, out b)) return b;
        string path = device == IntPtr.Zero ? "" : DevicePath(device);
        string id = device == IntPtr.Zero ? INJECTED : Identify(path);
        if (id == "") return null;
        b = Boards.Find(delegate (Board x) { return x.Id == id; });
        if (b == null)
        {
            if (Boards.Count >= MAX_BOARDS) return null;
            b = new Board();
            b.Number = Boards.Count;
            b.Id = id;
            Boards.Add(b);
        }
        if (b.Name == "") b.Name = ProductName(path);
        ByHandle[device] = b;
        SendName(b);
        Log("board " + (b.Number + 1) + ": " + (b.Name == "" ? "(no name)" : b.Name) + "   " + b.Id + "   " + path);
        return b;
    }

    static string DevicePath(IntPtr device)
    {
        uint size = 0;
        GetRawInputDeviceInfo(device, RIDI_DEVICENAME, null, ref size);
        if (size == 0) return "";
        StringBuilder s = new StringBuilder((int)size + 1);
        if (GetRawInputDeviceInfo(device, RIDI_DEVICENAME, s, ref size) < 0) return "";
        return s.ToString();
    }

    // \\?\HID#VID_0513&PID_0318&MI_00#A&5E53F32&0&0000#{884b96c3-...} -> the id of the box it's in
    static string Identify(string path)
    {
        if (path == "") return "";
        string[] parts = path.Replace(@"\\?\", "").Split('#');
        if (parts.Length < 3) return path;
        string instance = parts[0] + @"\" + parts[1] + @"\" + parts[2];
        uint node;
        if (CM_Locate_DevNodeW(out node, instance, 0) == 0)
        {
            DEVPROPKEY key = new DEVPROPKEY();
            key.fmtid = new Guid("8c7ed206-3f8a-4827-b3ab-ae9e1faefc6c");   // DEVPKEY_Device_ContainerId
            key.pid = 2;
            byte[] guid = new byte[16];
            uint size = 16, type;
            if (CM_Get_DevNode_PropertyW(node, ref key, out type, guid, ref size, 0) == 0 && size == 16)
            {
                string c = new Guid(guid).ToString("B");
                if (c != NO_CONTAINER) return c;
            }
        }
        // (built-in keyboards all share "no container": their VID and PID tell them apart)
        string[] bits = parts[1].Split('&');
        return bits.Length >= 2 ? bits[0] + "&" + bits[1] : parts[1];
    }

    static string ProductName(string path)
    {
        if (path == "") return "";
        Microsoft.Win32.SafeHandles.SafeFileHandle h = CreateFile(path, 0, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
        if (h.IsInvalid) return "";
        try
        {
            byte[] buf = new byte[256];
            if (!HidD_GetProductString(h, buf, buf.Length)) return "";
            string s = Encoding.Unicode.GetString(buf);
            int end = s.IndexOf('\0');
            return (end >= 0 ? s.Substring(0, end) : s).Trim();
        }
        finally { h.Dispose(); }
    }

    // ---- input --------------------------------------------------------------------------------

    class Sink : NativeWindow
    {
        public Sink()
        {
            CreateParams p = new CreateParams();
            p.Parent = new IntPtr(-3);    // HWND_MESSAGE: a window nobody can see
            CreateHandle(p);
            RAWINPUTDEVICE[] d = new RAWINPUTDEVICE[2];
            d[0].page = 1; d[0].usage = 6; d[0].flags = RIDEV_INPUTSINK; d[0].target = Handle;    // keyboards
            d[1].page = 1; d[1].usage = 2; d[1].flags = RIDEV_INPUTSINK; d[1].target = Handle;    // mice
            if (!RegisterRawInputDevices(d, 2, Marshal.SizeOf(typeof(RAWINPUTDEVICE)))) Log("couldn't listen (error " + Marshal.GetLastWin32Error() + ")");
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == WM_INPUT) Read(m.LParam);
            base.WndProc(ref m);
        }
    }

    static byte[] Raw = new byte[128];

    static void Read(IntPtr handle)
    {
        CheckFront();
        if (!InFront) return;
        uint size = (uint)Raw.Length;
        uint header = (uint)(8 + 2 * IntPtr.Size);
        GCHandle pin = GCHandle.Alloc(Raw, GCHandleType.Pinned);
        try
        {
            IntPtr buf = pin.AddrOfPinnedObject();
            if (GetRawInputData(handle, RID_INPUT, buf, ref size, header) < 0) return;
            int type = Marshal.ReadInt32(buf, 0);
            IntPtr device = Marshal.ReadIntPtr(buf, 8);
            Board b = BoardOf(device);
            if (b == null) return;
            if (type == RIM_TYPEKEYBOARD) Key(b, (ushort)Marshal.ReadInt16(buf, (int)header), (ushort)Marshal.ReadInt16(buf, (int)header + 2));
            else if (type == RIM_TYPEMOUSE) Click(b, (ushort)Marshal.ReadInt16(buf, (int)header + 4));
        }
        finally { pin.Free(); }
    }

    static void Key(Board b, ushort make, ushort flags)
    {
        if ((flags & RI_KEY_E1) != 0 || make == 0 || make >= 0x80) return;    // Pause, and "overrun"
        bool e0 = (flags & RI_KEY_E0) != 0;
        if (e0 && (make == 0x2A || make == 0x36)) return;                     // the fake shifts around Print Screen
        int key = make | (e0 ? 0x100 : 0);
        bool changed = (flags & RI_KEY_BREAK) != 0 ? b.Held.Remove(key) : b.Held.Add(key);
        if (!changed) return;     // (a held key repeats)
        b.Keys = true;
        Log("board " + (b.Number + 1) + ": key 0x" + key.ToString("x3") + ((flags & RI_KEY_BREAK) != 0 ? " up" : " down"));
        SendState(b);
    }

    // RI_MOUSE_* come in down, up pairs: left, right, middle, back, forward
    static readonly int[] MouseButtons = { 1, 2, 3, 8, 9 };

    static void Click(Board b, ushort flags)
    {
        int was = b.Buttons;
        for (int i = 0; i < MouseButtons.Length; i++)
        {
            if ((flags & (1 << (2 * i))) != 0) b.Buttons |= 1 << MouseButtons[i];
            if ((flags & (2 << (2 * i))) != 0) b.Buttons &= ~(1 << MouseButtons[i]);
        }
        if (b.Buttons == was) return;
        b.Mouse = true;
        Log("board " + (b.Number + 1) + ": mouse buttons " + b.Buttons);
        SendState(b);
    }

    // ---- to the game --------------------------------------------------------------------------

    static void Send(byte[] p)
    {
        try { Udp.Send(p, p.Length, Game); } catch { }
    }

    static void SendState(Board b)
    {
        int count = Math.Min(b.Held.Count, MAX_KEYS);
        byte[] p = new byte[8 + 2 * count];
        p[0] = (byte)'K'; p[1] = (byte)'B'; p[2] = (byte)'1'; p[3] = (byte)b.Number;
        p[4] = (byte)((b.Keys ? 1 : 0) | (b.Mouse ? 2 : 0));
        p[5] = (byte)b.Buttons; p[6] = (byte)(b.Buttons >> 8);
        p[7] = (byte)count;
        int at = 8;
        foreach (int key in b.Held)
        {
            if (at >= p.Length) break;
            p[at++] = (byte)key;
            p[at++] = (byte)(key >> 8);
        }
        Send(p);
    }

    static void SendName(Board b)
    {
        byte[] id = Encoding.ASCII.GetBytes(b.Id);
        byte[] name = Encoding.UTF8.GetBytes(b.Name);
        byte[] p = new byte[6 + id.Length + Math.Min(name.Length, 64)];
        p[0] = (byte)'K'; p[1] = (byte)'B'; p[2] = (byte)'N'; p[3] = (byte)b.Number;
        p[4] = (byte)id.Length;
        Array.Copy(id, 0, p, 5, id.Length);
        p[5 + id.Length] = (byte)Math.Min(name.Length, 64);
        Array.Copy(name, 0, p, 6 + id.Length, Math.Min(name.Length, 64));
        Send(p);
    }

    // ---- Windows -----------------------------------------------------------------------------

    const int WM_INPUT = 0x00FF;
    const uint RID_INPUT = 0x10000003;
    const uint RIDI_DEVICENAME = 0x20000007;
    const int RIDEV_INPUTSINK = 0x00000100;
    const int RIM_TYPEMOUSE = 0, RIM_TYPEKEYBOARD = 1, RIM_TYPEHID = 2;
    const int RI_KEY_BREAK = 1, RI_KEY_E0 = 2, RI_KEY_E1 = 4;

    [StructLayout(LayoutKind.Sequential)]
    struct RAWINPUTDEVICE { public ushort page, usage; public int flags; public IntPtr target; }
    [StructLayout(LayoutKind.Sequential)]
    struct RAWINPUTDEVICELIST { public IntPtr device; public int type; }
    [StructLayout(LayoutKind.Sequential)]
    struct DEVPROPKEY { public Guid fmtid; public uint pid; }

    [DllImport("user32.dll", SetLastError = true)] static extern bool RegisterRawInputDevices(RAWINPUTDEVICE[] d, int count, int size);
    [DllImport("user32.dll")] static extern int GetRawInputData(IntPtr handle, uint command, IntPtr data, ref uint size, uint header);
    [DllImport("user32.dll")] static extern int GetRawInputDeviceList([Out] RAWINPUTDEVICELIST[] list, ref uint count, int size);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "GetRawInputDeviceInfoW")]
    static extern int GetRawInputDeviceInfo(IntPtr device, uint command, StringBuilder data, ref uint size);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("cfgmgr32.dll", CharSet = CharSet.Unicode)] static extern int CM_Locate_DevNodeW(out uint node, string instance, uint flags);
    [DllImport("cfgmgr32.dll", CharSet = CharSet.Unicode)]
    static extern int CM_Get_DevNode_PropertyW(uint node, ref DEVPROPKEY key, out uint type, byte[] buffer, ref uint size, uint flags);
    [DllImport("hid.dll")] static extern bool HidD_GetProductString(Microsoft.Win32.SafeHandles.SafeFileHandle h, byte[] buffer, int size);
    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    static extern Microsoft.Win32.SafeHandles.SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
}
