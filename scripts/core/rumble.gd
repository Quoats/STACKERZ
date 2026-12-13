class_name Rumble

## Controller vibration. Presentation only: gameplay calls it the way it calls
## Sfx.play, and nothing ever reads it back, so it can't touch online sync.
## Off with the "Rumble" setting. Keyboards and other machines' players have no
## pad here (device < 0), so they're skipped.

# [weak motor, strong motor, seconds]
const HIT := [0.45, 0.6, 0.22]        # lost your power-up (or your mount)
const KNOCKOUT := [0.8, 1.0, 0.45]    # knocked out / fell in
const POUND := [0.15, 0.55, 0.14]     # a ground pound hits the floor
const SYNC := [0.7, 1.0, 0.35]        # ...in sync with friends: the shockwave
const CATCH := [0.4, 0.0, 0.1]        # caught a pass / got caught


static func buzz(device: int, kind: Array) -> void:
	if device < 0 or not bool(Session.settings.get("rumble", true)) or DisplayServer.get_name() == "headless":
		return
	Input.start_joy_vibration(device, kind[0], kind[1], kind[2])
