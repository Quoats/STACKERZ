// WiimoteHelper: reads Wii Remotes (and their Nunchuks) over Windows' own HID layer and hands the
// buttons to the game over UDP on this PC (127.0.0.1:47200). No drivers, no installs.
//
// Build (tools/wiimote_helper/build.py does it): the C# compiler that ships with Windows,
//   csc /target:winexe  /out:wiimote_helper.exe WiimoteHelper.cs          (quiet: the game starts this)
//   csc /target:exe /define:TESTCONSOLE /out:wiimote_test.exe WiimoteHelper.cs   (prints what it sees)
//
// Pair the remote once with wiimote_pair.exe (the lobby's Pair Wii Remote button runs it) and press
// its red SYNC button. After that any button wakes it: Windows connects it, this helper finds it by
// itself, lights its LED and starts sending. C# 5: this is built with the compiler Windows has, so no newer syntax.
//
// Packet to the game (little endian), 20 bytes:
//   0..2  'W','M','1'        3 remote number (0, 1, ...)      4 extension: 0 none, 1 Nunchuk, 2 other, 255 gone
//   5..6  core buttons       7 stick x (0..255)  8 stick y (0..255)   9 Nunchuk buttons: bit0 C, bit1 Z
//   10..12 remote accel xyz  13..15 Nunchuk accel xyz   16 battery 0..255   17..19 spare
// Core buttons: 1 Left, 2 Right, 4 Down, 8 Up, 16 Plus, 256 Two, 512 One, 1024 B, 2048 A, 4096 Minus, 32768 Home.

using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32.SafeHandles;

static class WiimoteHelper
{
    const int PORT = 47200;
    const int GAME_RATE_MS = 16;          // the heartbeat: a packet this often while a remote is there
    const int BEAT_MS = 400;              // ...and this often while wiimote_pair.exe has them quiet
    const int SETUP_AGAIN_MS = 1000;
    static bool Pairing;
    static readonly object Gate = new object();
    static UdpClient Udp;
    static IPEndPoint Game = new IPEndPoint(IPAddress.Loopback, PORT);
    static List<Remote> Remotes = new List<Remote>();
    static bool Verbose;
    static List<string> Nintendo = new List<string>();

    [STAThread]
    static int Main(string[] args)
    {
#if TESTCONSOLE
        Verbose = true;
        Console.WriteLine("Wii Remote test. Press buttons on the remote (Ctrl+C to stop).");
        Console.WriteLine("If nothing appears: pair it in Windows Bluetooth settings, press a button to wake it,");
        Console.WriteLine("and close Touchmote / Dolphin / anything else that uses it.");
#endif
        // the game starts us with "--parent <its process id>" and we go when it does
        for (int i = 0; i + 1 < args.Length; i++)
        {
            if (args[i] == "--parent")
            {
                int pid;
                if (int.TryParse(args[i + 1], out pid))
                {
                    Thread watch = new Thread(delegate ()
                    {
                        try { System.Diagnostics.Process.GetProcessById(pid).WaitForExit(); } catch { }
                        lock (Gate) { foreach (Remote r in Remotes) r.Rest(); }   // (a remote nobody's reading shouldn't stream)
                        Environment.Exit(0);
                    });
                    watch.IsBackground = true;
                    watch.Start();
                }
            }
        }
        // only one of us at a time: a second copy just leaves
        bool fresh;
        using (new Mutex(true, "StackerzWiimoteHelper" + (Verbose ? "Test" : ""), out fresh))
        {
            if (!fresh) return 0;
            Udp = new UdpClient();
            int idle = 0;
            while (true)
            {
                try { Scan(); } catch (Exception e) { Log("scan: " + e.Message); }
                lock (Gate) { Remotes.RemoveAll(delegate (Remote r) { return r.Dead; }); }
                WatchForPairing();
                Thread.Sleep(Pairing ? BEAT_MS : 1000);
                lock (Gate) { idle = Remotes.Count == 0 ? idle + 1 : 0; }
                if (idle == 10 && Verbose) Log("no Wii Remote found yet. Windows has to show it as a Bluetooth HID device: pair it (wiimote_pair.exe), then press a button on it.");
            }
        }
    }

    static void Log(string s)
    {
        if (Verbose) Console.WriteLine(s);
    }

    static void Send(byte[] packet)
    {
        try { Udp.Send(packet, packet.Length, Game); } catch { }
    }

    // wiimote_pair.exe holds this while it runs. Streaming remotes keep the radio busy, so they go quiet
    // (buttons only, when they change) and a heartbeat keeps them in the game until it's done.
    static void WatchForPairing()
    {
        Mutex m;
        bool now = Mutex.TryOpenExisting("StackerzWiimotePairing", out m);
        if (now) m.Dispose();
        lock (Gate)
        {
            if (now != Pairing)
            {
                Pairing = now;
                foreach (Remote r in Remotes) r.SetMode();
            }
            if (Pairing) foreach (Remote r in Remotes) r.Beat();
        }
    }

    // ---- finding remotes ----------------------------------------------------------------

    static void Scan()
    {
        Guid hid;
        HidD_GetHidGuid(out hid);
        IntPtr set = SetupDiGetClassDevs(ref hid, null, IntPtr.Zero, 0x12);  // present | interface
        if (set == IntPtr.Zero || set == new IntPtr(-1)) return;
        try
        {
            for (int i = 0; ; i++)
            {
                SP_DEVICE_INTERFACE_DATA data = new SP_DEVICE_INTERFACE_DATA();
                data.cbSize = Marshal.SizeOf(typeof(SP_DEVICE_INTERFACE_DATA));
                if (!SetupDiEnumDeviceInterfaces(set, IntPtr.Zero, ref hid, i, ref data)) break;
                SP_DEVICE_INTERFACE_DETAIL_DATA detail = new SP_DEVICE_INTERFACE_DETAIL_DATA();
                detail.cbSize = IntPtr.Size == 8 ? 8 : 6;
                int need;
                if (!SetupDiGetDeviceInterfaceDetail(set, ref data, ref detail, Marshal.SizeOf(typeof(SP_DEVICE_INTERFACE_DETAIL_DATA)), out need, IntPtr.Zero)) continue;
                string path = detail.DevicePath;
                string low = path.ToLowerInvariant();
                // a Bluetooth HID device's path spells it vid&0002057e_pid&0306 (USB ones vid_057e&pid_0306)
                if (!low.Contains("057e")) continue;
                if (Verbose && !Nintendo.Contains(low))
                {
                    Nintendo.Add(low);
                    Log("Nintendo HID device: " + path);
                }
                if (!(low.Contains("pid&0306") || low.Contains("pid_0306") || low.Contains("pid&0330") || low.Contains("pid_0330"))) continue;
                bool known = false;
                lock (Gate) { foreach (Remote r in Remotes) if (r.Path == low) known = true; }
                if (known) continue;
                SafeFileHandle h = CreateFile(path, 0xC0000000, 3, IntPtr.Zero, 3, 0x40000000, IntPtr.Zero);
                if (h.IsInvalid)
                {
                    Log("found a Wii Remote but could not open it (error " + Marshal.GetLastWin32Error() + "): is Touchmote or another program using it?");
                    continue;
                }
                Remote rem = new Remote(h, low);
                lock (Gate) { rem.Number = FreeNumber(); Remotes.Add(rem); }
                rem.Start();
                Log("Wii Remote " + (rem.Number + 1) + " connected");
            }
        }
        finally { SetupDiDestroyDeviceInfoList(set); }
    }

    static int FreeNumber()
    {
        for (int n = 0; n < 8; n++)
        {
            bool used = false;
            foreach (Remote r in Remotes) if (r.Number == n) used = true;
            if (!used) return n;
        }
        return 7;
    }

    // ---- one remote -----------------------------------------------------------------------

    class Remote
    {
        public string Path;
        public int Number;
        public bool Dead;
        SafeFileHandle handle;
        FileStream stream;
        Thread reader;
        int ext;                   // 0 none, 1 Nunchuk, 2 something else
        bool extReady;
        ushort buttons;
        byte[] accel = new byte[3];
        byte[] nAccel = new byte[3];
        byte sx = 128, sy = 128, nbtn, battery;
        long lastSent;
        int lastSetUp;
        string lastText = "";

        public Remote(SafeFileHandle h, string path) { handle = h; Path = path; }

        public void Start()
        {
            stream = new FileStream(handle, FileAccess.ReadWrite, 22, true);
            reader = new Thread(Loop);
            reader.IsBackground = true;
            reader.Start();
        }

        void Write(byte[] report)
        {
            byte[] b = new byte[22];
            Array.Copy(report, b, Math.Min(report.Length, 22));
            // the Microsoft Bluetooth stack wants SetOutputReport; other stacks take a plain write
            if (HidD_SetOutputReport(handle, b, b.Length)) return;
            try { stream.Write(b, 0, b.Length); stream.Flush(); } catch { }
        }

        void WriteRegister(int address, byte value)
        {
            byte[] r = new byte[22];
            r[0] = 0x16; r[1] = 0x04;                       // write, register space
            r[2] = (byte)(address >> 16); r[3] = (byte)(address >> 8); r[4] = (byte)address;
            r[5] = 1; r[6] = value;
            Write(r);
        }

        public void SetMode()
        {
            if (Pairing) Rest();
            else Write(new byte[] { 0x12, 0x04, 0x35 });    // continuous: buttons, accelerometer, 16 extension bytes
        }

        public void Rest()
        {
            Write(new byte[] { 0x12, 0x00, 0x30 });         // buttons only, when they change
        }

        public void Beat()
        {
            Publish(true);
        }

        // light, ask how it is, start reading. Also whenever it's found not streaming: a remote that comes back
        // on the same handle has forgotten all this.
        void SetUp()
        {
            lastSetUp = Environment.TickCount;
            Write(new byte[] { 0x11, (byte)(0x10 << Math.Min(Number, 3)) });   // light this remote's LED
            Write(new byte[] { 0x15, 0x00 });                                    // ask how it is (battery, extension)
            SetMode();
        }

        void InitExtension()
        {
            WriteRegister(0xA400F0, 0x55);
            Thread.Sleep(30);
            WriteRegister(0xA400FB, 0x00);
            Thread.Sleep(30);
            byte[] ask = new byte[22];
            ask[0] = 0x17; ask[1] = 0x04; ask[2] = 0xA4; ask[3] = 0x00; ask[4] = 0xFA; ask[5] = 0; ask[6] = 6;  // read its id
            Write(ask);
        }

        void Loop()
        {
            byte[] buf = new byte[22];
            try
            {
                SetUp();
                while (!Dead)
                {
                    int n = stream.Read(buf, 0, buf.Length);
                    if (n <= 0) break;
                    Handle(buf);
                }
            }
            catch (Exception e) { Log("Wii Remote " + (Number + 1) + ": " + e.Message); }
            Dead = true;
            byte[] gone = Packet();
            gone[4] = 255;
            Send(gone);
            Log("Wii Remote " + (Number + 1) + " disconnected");
            try { stream.Close(); } catch { }
        }

        void Handle(byte[] r)
        {
            byte id = r[0];
            if (id == 0x20)  // status
            {
                battery = r[6];
                bool plugged = (r[3] & 0x02) != 0;
                if (plugged) { extReady = false; ext = 0; InitExtension(); }
                else { ext = 0; extReady = false; }
                SetMode();   // (a status report resets the reporting mode)
                Core(r, 1);
                Publish(true);
                return;
            }
            if (id == 0x21)  // the extension's id
            {
                Core(r, 1);
                // the reply: bytes 1-2 buttons, 3 size and error, 4-5 address, then the six id bytes from 6.
                // A Nunchuk's id is 00 00 A4 20 00 00 (a Wii Remote Plus with Motion Plus passes it through as ... 04 05)
                bool failed = (r[3] & 0x0F) != 0;
                if (!failed && r[8] == 0xA4 && r[9] == 0x20 && r[6] == 0x00 && r[7] == 0x00) ext = 1;
                else ext = 2;
                if (Verbose) Console.WriteLine("extension id: " + BitConverter.ToString(r, 6, 6) + (failed ? " (the read failed)" : ""));
                extReady = true;
                Publish(true);
                return;
            }
            if (id >= 0x30 && id <= 0x37)
            {
                Core(r, 1);
                if (id != 0x35 && !Pairing && Environment.TickCount - lastSetUp > SETUP_AGAIN_MS) SetUp();
                if (id == 0x35)
                {
                    accel[0] = r[3]; accel[1] = r[4]; accel[2] = r[5];
                    if (ext == 1)
                    {
                        sx = r[6]; sy = r[7];
                        nAccel[0] = r[8]; nAccel[1] = r[9]; nAccel[2] = r[10];
                        nbtn = (byte)(((r[11] & 1) == 0 ? 2 : 0) | ((r[11] & 2) == 0 ? 1 : 0));  // (0 means pressed)
                    }
                    else { sx = 128; sy = 128; nbtn = 0; }
                }
                Publish(false);
            }
        }

        void Core(byte[] r, int at)
        {
            ushort b = (ushort)(((r[at] & 0x1F) | ((r[at + 1] & 0x9F) << 8)));
            buttons = b;
        }

        byte[] Packet()
        {
            byte[] p = new byte[20];
            p[0] = (byte)'W'; p[1] = (byte)'M'; p[2] = (byte)'1'; p[3] = (byte)Number; p[4] = (byte)(extReady ? ext : 0);
            p[5] = (byte)(buttons & 0xFF); p[6] = (byte)(buttons >> 8);
            p[7] = sx; p[8] = sy; p[9] = nbtn;
            p[10] = accel[0]; p[11] = accel[1]; p[12] = accel[2];
            p[13] = nAccel[0]; p[14] = nAccel[1]; p[15] = nAccel[2];
            p[16] = battery;
            return p;
        }

        // every change goes out straight away, and a heartbeat keeps the game sure it's still there
        void Publish(bool force)
        {
            long now = Environment.TickCount;
            byte[] p = Packet();
            string text = BitConverter.ToString(p, 4, 6);
            if (!force && text == lastText && now - lastSent < GAME_RATE_MS) return;
            if (Verbose && text != lastText) Console.WriteLine("remote " + (Number + 1) + "  " + Describe());
            lastText = text;
            lastSent = now;
            Send(p);
        }

        string Describe()
        {
            StringBuilder s = new StringBuilder();
            string[] names = { "Left", "Right", "Down", "Up", "Plus" };
            for (int i = 0; i < 5; i++) if ((buttons & (1 << i)) != 0) s.Append(names[i] + " ");
            if ((buttons & 0x100) != 0) s.Append("Two ");
            if ((buttons & 0x200) != 0) s.Append("One ");
            if ((buttons & 0x400) != 0) s.Append("B ");
            if ((buttons & 0x800) != 0) s.Append("A ");
            if ((buttons & 0x1000) != 0) s.Append("Minus ");
            if ((buttons & 0x8000) != 0) s.Append("Home ");
            string e = !extReady ? "no extension" : (ext == 1 ? "Nunchuk" : "other extension");
            if (ext == 1 && extReady)
            {
                if ((nbtn & 1) != 0) s.Append("C ");
                if ((nbtn & 2) != 0) s.Append("Z ");
                e += string.Format(" stick {0},{1}", sx, sy);
            }
            return (s.Length == 0 ? "(no buttons)" : s.ToString().Trim()) + "   [" + e + ", battery " + battery + "]";
        }
    }

    // ---- Windows -----------------------------------------------------------------------------

    [StructLayout(LayoutKind.Sequential)]
    struct SP_DEVICE_INTERFACE_DATA { public int cbSize; public Guid InterfaceClassGuid; public int Flags; public IntPtr Reserved; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    struct SP_DEVICE_INTERFACE_DETAIL_DATA { public int cbSize; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 512)] public string DevicePath; }

    [DllImport("hid.dll")] static extern void HidD_GetHidGuid(out Guid g);
    [DllImport("hid.dll", SetLastError = true)] static extern bool HidD_SetOutputReport(SafeFileHandle h, byte[] buf, int len);
    [DllImport("setupapi.dll", CharSet = CharSet.Auto, SetLastError = true)]
    static extern IntPtr SetupDiGetClassDevs(ref Guid g, string enumerator, IntPtr hwnd, int flags);
    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiEnumDeviceInterfaces(IntPtr set, IntPtr devInfo, ref Guid g, int index, ref SP_DEVICE_INTERFACE_DATA data);
    [DllImport("setupapi.dll", CharSet = CharSet.Auto, SetLastError = true)]
    static extern bool SetupDiGetDeviceInterfaceDetail(IntPtr set, ref SP_DEVICE_INTERFACE_DATA data, ref SP_DEVICE_INTERFACE_DETAIL_DATA detail, int size, out int required, IntPtr devInfoData);
    [DllImport("setupapi.dll")] static extern bool SetupDiDestroyDeviceInfoList(IntPtr set);
    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
}
