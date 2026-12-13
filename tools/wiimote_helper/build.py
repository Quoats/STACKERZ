"""Builds the Wii Remote helper with the C# compiler Windows ships (no SDK needed).

    python tools/wiimote_helper/build.py

Writes tools/wiimote_helper/bin/wiimote_helper.exe (quiet: the game starts it) and
wiimote_test.exe (a console that prints what the remote does) and wiimote_pair.exe
(pairs a remote with Windows without the Settings dialog). Also keyboard_helper.exe
(tells the game which keyboard each press came from: the game starts it) and
keyboard_test.exe (prints what it sees).
"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BIN = os.path.join(HERE, "bin")
CSC = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Microsoft.NET", "Framework64", "v4.0.30319", "csc.exe")
SRC = os.path.join(HERE, "WiimoteHelper.cs")


def build(out, target, defines=(), src=SRC):
    cmd = [CSC, "/nologo", "/optimize+", "/target:" + target, "/platform:anycpu", "/out:" + os.path.join(BIN, out)]
    cmd += ["/define:" + d for d in defines]
    cmd.append(src)
    p = subprocess.run(cmd, capture_output=True, text=True)
    print(out, "ok" if p.returncode == 0 else "FAILED")
    if p.returncode != 0:
        print(p.stdout + p.stderr)
    return p.returncode == 0


if __name__ == "__main__":
    os.makedirs(BIN, exist_ok=True)
    ok = build("wiimote_helper.exe", "winexe")
    ok = build("wiimote_test.exe", "exe", ["TESTCONSOLE"]) and ok
    ok = build("wiimote_pair.exe", "exe", (), os.path.join(HERE, "WiimotePair.cs")) and ok
    keys = os.path.join(HERE, "KeyboardHelper.cs")
    ok = build("keyboard_helper.exe", "winexe", (), keys) and ok
    ok = build("keyboard_test.exe", "exe", ["TESTCONSOLE"], keys) and ok
    sys.exit(0 if ok else 1)
