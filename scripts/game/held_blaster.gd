class_name HeldBlaster extends Node2D

## The Blaster in a player's hand while they have it (Laser Tag gives everyone one): a little
## sci-fi pistol held out in front at shoulder height, in the player's colour. It bobs with their
## run, kicks back with a muzzle flash and a ring of sparks on each shot, and glows while it
## recharges. Presentation only: Player.shot_fx() starts the kick, nothing here is game state.

const HAND := Vector2(13.0, -35.0)   # the grip, from the feet (facing right)
const KICK_TIME := 0.16
const INK := Color(0.1, 0.07, 0.12)

var player: Player
var _kick := 0.0      # seconds left of the recoil
var _bob := 0.0


func _init(p: Player) -> void:
	player = p
	name = "HeldBlaster"
	z_index = 1           # (in front of the figure)
	visible = false


func _ready() -> void:
	material = Lighting.unlit()


## A shot: recoil, flash.
func kick() -> void:
	_kick = KICK_TIME


func _process(delta: float) -> void:
	var p := player
	var show := p.weapon() == "blaster" and not p.dead and p.mount == "" and not p.ladder \
		and p.carried == null and p.mode != Player.Mode.ROLL and p.mode != Player.Mode.CRAWL and not p.is_warping()
	visible = show
	if not show:
		_kick = 0.0
		return
	_kick = maxf(_kick - delta, 0.0)
	if p.grounded and absf(p.velocity.x) > 40.0:
		_bob += delta * absf(p.velocity.x) / 22.0
	scale.x = float(p.facing) if p.facing != 0 else 1.0
	var k := _kick / KICK_TIME
	position = HAND + Vector2(-7.0 * k, sin(_bob) * 1.5 - (6.0 if p.mode == Player.Mode.CROUCH else 0.0))
	rotation = -0.38 * k * scale.x   # (a kick up and back)
	queue_redraw()


func _draw() -> void:
	var k := _kick / KICK_TIME
	var charge := clampf(player.power_cd / Tuning.BLASTER_COOLDOWN, 0.0, 1.0)
	# the Blaster's own picture (PowerLooks.blaster: the HUD shows the same one), the charge light over it
	draw_texture(PowerLooks.blaster(), Vector2(-10, -14))
	draw_rect(Rect2(-1, -13, 7, 3), Color(0.3, 0.95, 1.0, 0.5 + 0.5 * (1.0 - charge)))  # (dim right after a shot)
	if k > 0.0:  # the shot: a flash at the muzzle and sparks flying off it
		var m := Vector2(30, -4)
		draw_circle(m, 13.0 * k, Color(1.0, 0.3, 0.55, 0.55 * k))
		draw_circle(m, 7.0 * k, Color(1.0, 0.85, 0.95, k))
		for i in 5:
			var a := -0.9 + i * 0.45
			var r := 10.0 + 14.0 * (1.0 - k)
			draw_line(m + Vector2.from_angle(a) * r * 0.5, m + Vector2.from_angle(a) * r, Color(1.0, 0.6, 0.8, k), 2.0)


func _box(r: Rect2, fill: Color, edge: float) -> void:
	if edge > 0.0:
		draw_rect(r.grow(edge), INK)
	draw_rect(r, fill)
