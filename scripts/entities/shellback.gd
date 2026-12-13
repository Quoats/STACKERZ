extends Enemy

## An armoured beetle (World 4). Its shell shrugs off stomps (you bounce off
## with a clang), spins and rolls. Only a ground pound on its back, a thrown
## friend, a star or a synced pound's shockwave beats it.


func setup() -> void:
	super()
	size = Vector2(52, 34)
	speed = float(prop("speed", 50))
	edge_turn = bool(prop("edge_turn", true))
	add_body(Vector2(46, 28))
	stompable = false
	spin_kills = false
	set_sprite("shellback", "walk")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	walk(dt)


func touch(p: Player) -> void:
	if dying:
		return
	var top := hit_rect().position.y
	if p.pound == Player.Pound.DROP and p.can_stomp(top):
		flip_die(signf(position.x - p.position.x))
		return
	if not p.has_star() and not p.thrown and p.can_stomp(top):
		p.stomp_bounce(-640.0)
		Sfx.play(&"bump", position, 1.4)
		return
	super(p)


func hit(how: String, from_x: float) -> void:
	if how in ["spin", "bump", "shell"]:
		dir = signf(position.x - from_x) if position.x != from_x else -dir
		Sfx.play(&"bump", position, 1.4)
		return
	super(how, from_x)
