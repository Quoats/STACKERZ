STACKERZ - {VERSION}
=====================

Co-op platforming for up to 12 players: stack on each other's heads, throw your
friends, ride mounts, beat 8 worlds of bosses. Couch co-op and online.

RUNNING IT
- Unzip the folder anywhere and double-click STACKERZ.exe. No install.
- Windows may say "Windows protected your PC" (the exe isn't signed): click
  "More info", then "Run anyway".
- The first time you host, Windows Firewall asks about network access: allow it
  (tick Private networks, and Public too if you're on one).
- Fullscreen: F11. Saves live in %APPDATA%\Godot\app_userdata\STACKERZ\

CONTROLS (pads use Xbox names; the pause menu has a full Controls page)
- Pad:        stick move, A jump, X run, RB grab / throw, LT crouch, Y spin, Start pause
- Keyboard:   A/D move, Space or W jump, Shift run, F grab, S down, C crouch, E spin, Esc pause
- Keyboard 2: arrows move, Up jump, Numpad 1 run, Numpad 2 grab, Numpad 3 spin
- Lobby: A / Space joins and readies up, left / right picks a color, up / down
  (W / S) picks a hat, Start / Enter begins once everyone is ready.

PLAYING ONLINE
Everyone needs this exact same build ({VERSION}: it's shown at the bottom right
of the title screen). A different build gets turned away when it joins.

Host (one person):
 1. In the lobby, leave the port at 7777 and click Host.
 2. The line under the buttons says where friends join:
    - "internet: friends join 1.2.3.4 port 7777": your router opened the port by
      itself. Send that address to your friends.
    - "the router didn't open UDP port 7777": either forward UDP port 7777 to your
      PC in your router's settings (then give friends your public IP, from any
      "what is my IP" website), or use a LAN VPN (below).
    - On the same Wi-Fi / LAN, friends just use the "LAN IP" shown there.
 3. Join with your own pads / keyboard, everyone readies up, press Start.

Friends:
 1. Join your own players in the lobby first (they come along).
 2. Type the host's IP and port next to "IP", click Join.
 3. Ready up. The host's progress and levels are what everybody plays.

If the host's router can't open ports (or you just want it easy): install the same
free LAN VPN on every PC - Radmin VPN, ZeroTier or Tailscale - join one network,
and use the host's VPN address (Radmin: 26.x.x.x, ZeroTier / Tailscale: shown in
the app) as the IP.

Good to know:
- The game adds a little input delay online, more the further apart you are (it
  measures the ping each time a level starts). Under ~100 ms ping feels fine.
- Join from the lobby: a round in progress can't be joined. If someone drops, the
  host's game pauses and the rest can carry on without them.
- "Out of sync!" means the machines disagreed. Go back to the lobby and start the
  level again, and send the host's log file (below) to whoever made the game.
- Logs: %APPDATA%\Godot\app_userdata\STACKERZ\logs\godot.log

WII REMOTE (+ NUNCHUK)
Pair the remote once: run wiimote_pair.exe (or Pair Wii Remote in the lobby) and press the red SYNC button
under the battery cover until it says it's done. After that any button connects it, even after closing the game.
(Holding 1 + 2 also pairs it, but only until it turns off. Windows 11's own Add device dialog asks for a PIN
there isn't; this skips it.) Keep wiimote_helper.exe next to STACKERZ.exe: the game starts it by itself and the remote
shows up as a controller. With a Nunchuk: stick moves, A jumps, C runs, Z crouches / rolls, 1 and Home spin,
2 runs, + pauses, - is storage, B pounds in the air and crouches / crawls on the ground (no roll),
Z also air rolls, D-pad down grabs and throws, left / right previous / next.
Nothing happens? Run wiimote_test.exe and press buttons: it prints what it sees.

SEPARATE KEYBOARDS
Turn on "Separate keyboards" in Settings, then press Space on a second keyboard to join as a new player, with its
own binds on its Controls page. A touchpad built into it is its own; to give it another mouse, click that mouse
while binding on its Controls page. Keep keyboard_helper.exe next to STACKERZ.exe. It only listens while the game's
window is in front and sends nothing off this PC. Nothing happens? Run keyboard_test.exe: it prints what it sees.
