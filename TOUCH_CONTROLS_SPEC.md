# Touch controls spec (parked, 2026-11-15)

Status: **specced, not started.** The user wants this saved for later. Don't build it until they ask.

Goal: better touchscreen support plus simple on-screen controls for single player (one touch player as P1;
others can still join with controllers). Mainly for the browser build on phones/tablets
(https://quoats.github.io/STACKERZ/, home-screen app). Windows touch laptops get it too.

## Why it fits
InputHub already turns every device into an InputFrame (stick x/y plus JUMP/RUN/GRAB/CROUCH/SPIN/POUND/PAUSE...
bits). Wii Remotes (WiimoteBridge) and the keyboard helper (KeyboardBridge) are extra "devices" in
`InputHub.all_devices()`. Touch would be one more virtual device (e.g. `TOUCH := -10`) fed by an overlay, so
the player, physics, bots and saves stay untouched. The browser build has no online play, so lockstep isn't
affected.

## Phase 1: on-screen gamepad (small-medium)
- New CanvasLayer overlay (e.g. `scripts/ui/touch_pad.gd`) reading InputEventScreenTouch/Drag, multi-touch.
- **Stick:** floating stick on the left half, appearing where the thumb lands. Down = crouch/crawl (InputFrame.DOWN);
  down in mid-air pounds (the existing stick_pound setting).
- **Buttons on the right**, see-through: big Jump, plus Run, Grab/Throw and Spin. Run could optionally be a toggle
  (no three-finger holds).
- **Top corners:** Pause and Inventory buttons.
- Touch device joins as P1 like any other device.

## Phase 2: settings (small)
- `touch_controls`: Auto / On / Off. Auto shows the overlay on the first touch and hides it when a pad or
  keyboard is used (covers Bluetooth-pad phone players).
- Button size, opacity, left-handed swap.
- While touch is active: hide the keyboard hint bar and move the HUD player card up out from under the thumbs.

## Phase 3: menus by touch (the big part)
- Already tappable: Godot's emulate-mouse-from-touch makes the Button nodes work (lobby Look/Name/Menu etc.).
- To do: the keyboard/pad list menus: mini menus, pause, shop, inventory/costumes, level select, rebind page,
  bubble/bots panels. Each needs tap-row-to-select, tap again to confirm, swipe to scroll, and an on-screen Back.
- Also needed: "Tap to join" in the lobby.
- About 10-15 screens to go through. Cheaper fallback: a menu-only virtual D-pad (feels worse).

## Risks / notes
- Haptics: browsers can vibrate on Android but not on iPhone.
- 16:9 HUD on a phone is cramped; the web build now draws edge to edge (viewport-fit=cover), so keep
  buttons clear of the notch and home bar.
- Tests: feed fake touch events into the overlay in moveset_test to check the stick/button-to-InputFrame
  mapping. How it feels needs the user's phone.

## Size
Phases 1+2: about one working session. Phase 3: about another one or two.
