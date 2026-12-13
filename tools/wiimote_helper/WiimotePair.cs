// WiimotePair: pairs a Wii Remote with Windows without the Settings dialog (Windows 11's asks for a
// PIN there isn't and gives up). It does what Touchmote does: finds the remote, hands Windows the
// PIN itself, and turns on the remote's HID service. Run it, then press the red SYNC button under
// the battery cover (the four lights blink), and wait.
//
// SYNC is a one-time setup: the remote remembers this PC, so from then on any button wakes it and it
// connects by itself. Holding 1 + 2 pairs too, but a remote doesn't remember that when it turns off.
//
// Built by tools/wiimote_helper/build.py with the C# compiler Windows ships (C# 5: no newer syntax).
// The PIN is six raw bytes, the address backwards: the PC's for SYNC, the remote's own for 1 + 2.
//
//   --quiet        the game started us: no window, no waiting at the end
//   --log FILE     where it says what it does (default: wiimote_pair.log beside this exe)
//   --forget       forget every Wii Remote Windows has, and stop

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

static class WiimotePair
{
    static readonly Guid HID = new Guid("00001124-0000-1000-8000-00805f9b34fb");
    const int MAX_REMOTES = 8;
    const int QUIET_ROUNDS = 12;       // about 35 seconds of nothing blinking, and it stops
    const int NAME_WAIT_MS = 3000;
    const int CONNECT_WAIT_MS = 4000;
    const uint ALREADY_PAIRED = 259;   // ERROR_NO_MORE_ITEMS
    const uint BAD_PARAMETER = 87;     // what turning the service on says when it's already on

    static bool Quiet;
    static string LogPath;

    // everything it says goes to the console and, for the game, to a log file the game reads
    static void Say(string s)
    {
        Console.WriteLine(s);
        if (LogPath != null)
        {
            try { File.AppendAllText(LogPath, s + "\r\n"); } catch { }
        }
    }

    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr hwnd, int cmd);

    static int Main(string[] args)
    {
        bool forget = false;
        for (int i = 0; i < args.Length; i++)
        {
            if (args[i] == "--quiet") Quiet = true;
            if (args[i] == "--forget") forget = true;
            if (args[i] == "--log" && i + 1 < args.Length) LogPath = args[i + 1];
        }
        if (LogPath == null) LogPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "wiimote_pair.log");
        if (Quiet) ShowWindow(GetConsoleWindow(), 0);
        try { File.WriteAllText(LogPath, ""); } catch { }
        // while this exists the game's helper keeps the remotes it reads quiet: a streaming remote keeps the radio busy
        Mutex pairing = new Mutex(false, "StackerzWiimotePairing");
        IntPtr radio;
        ulong host = 0;
        if (!OpenRadio(out radio, out host))
        {
            Say("No Bluetooth radio found. Is Bluetooth turned on in Windows?");
            return Done(1);
        }
        if (forget)
        {
            foreach (DEVICE_INFO old in SearchAll(radio)) Forget(old);
            Say("Done. Windows has no Wii Remotes now.");
            return Done(0);
        }
        Say("Wii Remote pairing");
        Say("Press the red SYNC button under the remote's battery cover (its lights blink). You only need to do this once.");
        Say("(Holding 1 + 2 also works, but only until the remote turns off.) Ctrl+C to stop.\n");
        // 1. Remotes Windows already has: left as they are. One that's asleep isn't broken: it comes back by itself.
        int ready = 0;
        foreach (DEVICE_INFO old in SearchAll(radio))
        {
            DEVICE_INFO o = old;
            if (o.connected != 0)
            {
                Say("Remote " + Hex(o.address) + " is connected.");
                EnableHid(radio, ref o);
                ready++;
            }
            else Say("Remote " + Hex(o.address) + " is paired: a button wakes it. (Press its SYNC button to pair it again.)");
        }
        // 2. Look for blinking remotes: short scans, and it only ever talks to a Wii Remote. After each one it
        //    keeps looking for the next, and stops after a quiet while.
        int quiet = 0;
        List<ulong> failed = new List<ulong>();
        while (quiet < QUIET_ROUNDS && ready < MAX_REMOTES)
        {
            Say("Looking... press SYNC on " + (ready == 0 ? "the remote" : "the next remote (or just close this when you have them all)"));
            List<DEVICE_INFO> found = Blinking(radio);
            if (found.Count == 0)
            {
                quiet++;
                Thread.Sleep(500);
                continue;
            }
            foreach (DEVICE_INFO f in found)
            {
                DEVICE_INFO d = f;
                Say("  found \"" + d.name + "\" " + Hex(d.address) + ", class 0x" + d.cls.ToString("x"));
                if (Pair(radio, ref d, host))
                {
                    ready++;
                    quiet = 0;
                    failed.Remove(d.address);
                }
                else
                {
                    Say("  it didn't pair: press SYNC again");
                    quiet++;
                    if (!failed.Contains(d.address)) failed.Add(d.address);
                }
            }
        }
        GC.KeepAlive(pairing);
        if (failed.Count > 0)
        {
            Say("\nCouldn't pair " + Hex(failed[0]) + ". Make sure its batteries are good, then try again.");
            return Done(2);
        }
        if (ready == 0)
        {
            Say("\nDidn't see a remote. Try again, and press SYNC once you see Looking.");
            return Done(2);
        }
        Say("\nDone. " + ready + " remote" + (ready == 1 ? "" : "s") + " ready. Start the game, or run wiimote_test.exe.");
        return Done(0);
    }

    // One blinking remote, start to finish. True if it's connected at the end.
    static bool Pair(IntPtr radio, ref DEVICE_INFO d, ulong host)
    {
        if (d.remembered != 0 || d.authenticated != 0)
        {
            Forget(d);          // its old pairing would get in the way: it's blinking, so someone wants it paired again
            Thread.Sleep(300);
            d.remembered = 0;
            d.authenticated = 0;
        }
        WaitForName(radio, ref d);
        string how = TryPins(radio, ref d, host);
        if (how == null)
        {
            // Windows can fail the PIN call on a remote it knows nothing about, without trying the radio.
            // Turning the service on does reach it (Dolphin connects remotes this way), and the PIN can follow on that link.
            Say("  connecting first...");
            uint r = SetHid(radio, ref d);
            if (r != 0)
            {
                Say("  couldn't connect (code " + r + ")");
                return false;
            }
            WaitForConnection(radio, ref d);
            how = TryPins(radio, ref d, host);
            if (how == null)
            {
                Say("Connected, but it took no PIN: it stays connected until it turns off.");
                return true;
            }
        }
        EnableHid(radio, ref d);
        Say(how == SYNC
            ? "Paired for good. From now on any button on this remote connects it."
            : "Paired until it turns off. For a one-time setup, pair it with its SYNC button instead.");
        return true;
    }

    const string SYNC = "SYNC";
    const string ONE_TWO = "1 + 2";
    static bool remoteFirst;

    // A wrong PIN can end the remote's pairing mode, so the order swaps each time: whichever way it was
    // put into pairing mode, the next press is offered the right one first.
    static string TryPins(IntPtr radio, ref DEVICE_INFO d, ulong host)
    {
        string[] names = remoteFirst ? new string[] { ONE_TWO, SYNC } : new string[] { SYNC, ONE_TWO };
        remoteFirst = !remoteFirst;
        foreach (string name in names)
        {
            string pin = Pin(name == SYNC ? host : d.address);
            Stopwatch took = Stopwatch.StartNew();
            uint r = BluetoothAuthenticateDevice(IntPtr.Zero, radio, ref d, pin, (uint)pin.Length);
            Say("  " + name + " PIN: " + (r == 0 ? "accepted" : "no (code " + r + ", " + took.ElapsedMilliseconds + " ms)"));
            if (r == 0 || r == ALREADY_PAIRED) return name;
        }
        return null;
    }

    // A new remote's name comes back a moment after the scan, and Windows knows it better once it has.
    // (Reading Windows' list: nothing goes over the air.)
    static void WaitForName(IntPtr radio, ref DEVICE_INFO d)
    {
        for (int t = 0; string.IsNullOrEmpty(d.name) && t < NAME_WAIT_MS; t += 250)
        {
            Thread.Sleep(250);
            DEVICE_INFO fresh = d;
            if (BluetoothGetDeviceInfo(radio, ref fresh) == 0) d = fresh;
        }
        if (!string.IsNullOrEmpty(d.name)) Say("  name: " + d.name);
    }

    static void WaitForConnection(IntPtr radio, ref DEVICE_INFO d)
    {
        for (int t = 0; d.connected == 0 && t < CONNECT_WAIT_MS; t += 250)
        {
            Thread.Sleep(250);
            DEVICE_INFO fresh = d;
            if (BluetoothGetDeviceInfo(radio, ref fresh) == 0) d = fresh;
        }
    }

    static uint SetHid(IntPtr radio, ref DEVICE_INFO d)
    {
        Guid hid = HID;
        return BluetoothSetServiceState(radio, ref d, ref hid, 1);
    }

    // listing the services first is what makes the remote remember the pairing (WiiPair does this too)
    static void EnableHid(IntPtr radio, ref DEVICE_INFO d)
    {
        uint count = 16;
        Guid[] guids = new Guid[16];
        BluetoothEnumerateInstalledServices(radio, ref d, ref count, guids);
        uint r = SetHid(radio, ref d);
        if (r != 0 && r != BAD_PARAMETER) Say("  controller service: code " + r);
    }

    static void Forget(DEVICE_INFO d)
    {
        ulong a = d.address;
        uint gone = BluetoothRemoveDevice(ref a);
        Say("Forgot the old pairing of " + Hex(d.address) + (gone == 0 ? "" : " (code " + gone + ")"));
    }

    // every Wii Remote in Windows' saved list
    static List<DEVICE_INFO> SearchAll(IntPtr radio)
    {
        SEARCH s = new SEARCH();
        s.size = Marshal.SizeOf(typeof(SEARCH));
        s.authenticated = 1; s.remembered = 1; s.connected = 1;
        s.radio = radio;
        return Find(s, false);
    }

    // A short scan: the remotes in pairing mode right now. New ones are all that are, and a saved one is
    // if the scan just saw it. A saved remote that's asleep doesn't answer a scan, so it's left alone.
    static List<DEVICE_INFO> Blinking(IntPtr radio)
    {
        Dictionary<ulong, string> before = new Dictionary<ulong, string>();
        foreach (DEVICE_INFO d in SearchAll(radio)) before[d.address] = Seen(d);
        SEARCH s = new SEARCH();
        s.size = Marshal.SizeOf(typeof(SEARCH));
        s.authenticated = 1; s.remembered = 1; s.unknown = 1;
        s.inquiry = 1; s.timeout = 2;
        s.radio = radio;
        List<DEVICE_INFO> out_ = new List<DEVICE_INFO>();
        foreach (DEVICE_INFO d in Find(s, true))
        {
            if (d.connected != 0) continue;
            string then;
            if (before.TryGetValue(d.address, out then) && then == Seen(d)) continue;
            out_.Add(d);
        }
        return out_;
    }

    static string Seen(DEVICE_INFO d)
    {
        return d.lastSeenLow + "." + d.lastSeenHigh;
    }

    static List<ulong> told = new List<ulong>();

    // Only a Wii Remote is ever returned.
    static List<DEVICE_INFO> Find(SEARCH s, bool listThem)
    {
        List<DEVICE_INFO> all = new List<DEVICE_INFO>();
        DEVICE_INFO d = new DEVICE_INFO();
        d.size = Marshal.SizeOf(typeof(DEVICE_INFO));
        IntPtr h = BluetoothFindFirstDevice(ref s, ref d);
        if (h == IntPtr.Zero) return all;
        try
        {
            do
            {
                if (listThem && d.remembered == 0 && !told.Contains(d.address))
                {
                    told.Add(d.address);
                    Say("    nearby: " + (string.IsNullOrEmpty(d.name) ? "(no name)" : d.name) + "  " + Hex(d.address));
                }
                if (IsWiimote(d)) all.Add(d);
                d.size = Marshal.SizeOf(typeof(DEVICE_INFO));
            } while (BluetoothFindNextDevice(h, ref d));
        }
        finally { BluetoothFindDeviceClose(h); }
        return all;
    }

    static int Done(int code)
    {
        if (!Quiet)
        {
            Say("\n(press Enter to close)");
            try { Console.ReadLine(); } catch { }
        }
        return code;
    }

    // the PIN as the Bluetooth stack wants it: a string whose six characters carry the six bytes
    static string Pin(ulong address)
    {
        char[] c = new char[6];
        for (int i = 0; i < 6; i++) c[i] = (char)(byte)(address >> (8 * i));
        return new string(c);
    }

    static string Hex(ulong a)
    {
        string s = "";
        for (int i = 5; i >= 0; i--) s += ((a >> (8 * i)) & 0xFF).ToString("x2") + (i > 0 ? ":" : "");
        return s;
    }

    static bool OpenRadio(out IntPtr radio, out ulong address)
    {
        FIND_RADIO p = new FIND_RADIO();
        p.size = Marshal.SizeOf(typeof(FIND_RADIO));
        address = 0;
        IntPtr find = BluetoothFindFirstRadio(ref p, out radio);
        if (find == IntPtr.Zero) return false;
        RADIO_INFO info = new RADIO_INFO();
        info.size = Marshal.SizeOf(typeof(RADIO_INFO));
        if (BluetoothGetRadioInfo(radio, ref info) == 0) address = info.address;
        return true;
    }

    // exactly the names Wii Remotes give (and a game controller's class), so nothing else is ever touched
    static bool IsWiimote(DEVICE_INFO d)
    {
        bool gamepad = (d.cls & 0x1F00) == 0x0500 || d.cls == 0;
        if (string.IsNullOrEmpty(d.name))
        {
            // a new remote often shows up before its name has come back: Nintendo's own address range + a game controller class is a Wii Remote
            return gamepad && IsNintendoAddress(d.address) && d.cls != 0;
        }
        bool named = d.name == "Nintendo RVL-CNT-01" || d.name == "Nintendo RVL-CNT-01-TR";
        return named && gamepad;
    }

    static readonly uint[] NintendoPrefixes = { 0x0009BF, 0x001656, 0x0017AB, 0x00191D, 0x0019FD, 0x001AE9, 0x001B7A, 0x001BEA,
        0x001CBE, 0x001DBC, 0x001E35, 0x001EA9, 0x001F32, 0x001FC5, 0x002147, 0x0021BD, 0x00224C, 0x0022AA, 0x0022D7, 0x002331,
        0x0023CC, 0x00241E, 0x002444, 0x0024F3, 0x0025A0, 0x0026A7, 0x002709, 0x04C8B1, 0x182A7B, 0x34AF2C, 0x40D28A, 0x58BDA3,
        0x5C521E, 0x78A2A0, 0x7CBB8A, 0x8CCDE8, 0x9CE635, 0xA45C27, 0xA4C0E1, 0xB88AEC, 0xCC9E00, 0xD86BF7, 0xE0E751, 0xE84ECE };

    static bool IsNintendoAddress(ulong a)
    {
        uint prefix = (uint)((a >> 24) & 0xFFFFFF);
        return Array.IndexOf(NintendoPrefixes, prefix) >= 0;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct FIND_RADIO { public int size; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct RADIO_INFO
    {
        public int size; public ulong address;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 248)] public string name;
        public uint cls; public ushort lmp; public ushort manufacturer;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct SEARCH
    {
        public int size; public int authenticated, remembered, unknown, connected, inquiry;
        public byte timeout; public IntPtr radio;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct DEVICE_INFO
    {
        public int size; public ulong address; public uint cls;
        public int connected, remembered, authenticated;
        public long lastSeenLow, lastSeenHigh, lastUsedLow, lastUsedHigh;   // two SYSTEMTIMEs
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 248)] public string name;
    }

    [DllImport("bthprops.cpl")] static extern IntPtr BluetoothFindFirstRadio(ref FIND_RADIO p, out IntPtr radio);
    [DllImport("bthprops.cpl")] static extern uint BluetoothGetRadioInfo(IntPtr radio, ref RADIO_INFO info);
    [DllImport("bthprops.cpl")] static extern uint BluetoothGetDeviceInfo(IntPtr radio, ref DEVICE_INFO d);
    [DllImport("bthprops.cpl")] static extern IntPtr BluetoothFindFirstDevice(ref SEARCH p, ref DEVICE_INFO d);
    [DllImport("bthprops.cpl")] static extern bool BluetoothFindNextDevice(IntPtr h, ref DEVICE_INFO d);
    [DllImport("bthprops.cpl")] static extern bool BluetoothFindDeviceClose(IntPtr h);
    [DllImport("bthprops.cpl", CharSet = CharSet.Unicode)]
    static extern uint BluetoothAuthenticateDevice(IntPtr hwnd, IntPtr radio, ref DEVICE_INFO d, string pass, uint length);
    [DllImport("bthprops.cpl")] static extern uint BluetoothSetServiceState(IntPtr radio, ref DEVICE_INFO d, ref Guid service, uint flags);
    [DllImport("bthprops.cpl")] static extern uint BluetoothRemoveDevice(ref ulong address);
    [DllImport("bthprops.cpl")] static extern uint BluetoothEnumerateInstalledServices(IntPtr radio, ref DEVICE_INFO d, ref uint count, [Out] Guid[] guids);
}
