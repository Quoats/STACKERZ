extends Node

## Autoload "Achievements": Steam-style achievements. Gameplay reports what
## happened (Achievements.add("stomps"), .reach("party", 8)) the way it plays a
## sound: presentation only, nothing in the simulation ever reads it back, so it
## can't touch online sync. Counts and unlocks are saved with the progress
## (Session.save_path, section "achievements"): each save has its own, so a fresh save earns them all again.
## Joined online, a guest plays the host's save, its achievements too (use_host): earned again there if that save
## hasn't them, nothing written to the guest's own save; leaving puts its own back (reload). Every achievement unlocks a hat
## (Hats); unlocking one pops a card up in the bottom-right corner over any screen.

signal unlocked(id: String)

# id, name, how to get it, the stat it counts, the goal, the hat it unlocks
const LIST := [
	["first_clear", "First Steps", "Clear any level.", "clears", 1, "cap"],
	["clear_25", "Seasoned", "Clear 25 levels.", "clears", 25, "mortarboard"],
	["stomp_50", "Stomp Squad", "Stomp 50 enemies.", "stomps", 50, "propeller"],
	["stomp_500", "Boot Camp", "Stomp 500 enemies.", "stomps", 500, "knight"],
	["coins_500", "Pocket Change", "Collect 500 coins.", "coins", 500, "beanie"],
	["coins_5000", "Fat Stacks", "Collect 5,000 coins.", "coins", 5000, "crown"],
	["throws_50", "Team Toss", "Throw your friends 50 times.", "throws", 50, "headband"],
	["catches_25", "Hot Potato", "Catch 25 passes from a friend.", "catches", 25, "jester"],
	["sync_1", "In Sync", "Land a synced ground pound.", "syncs", 1, "party"],
	["sync_25", "Earthquake", "Land 25 synced ground pounds.", "syncs", 25, "viking"],
	["sprouts_10", "Rescuer", "Rescue 10 sprouts.", "sprouts", 10, "flower"],
	["medals_10", "Crown Hunter", "Find 10 crowns.", "medals", 10, "bow"],
	["boss_1", "Giant Slayer", "Beat a boss.", "bosses", 1, "horns"],
	["dragon", "Dragon Tamer", "Beat the Sky Dragon.", "dragon", 1, "dragon"],
	["skeleton", "Bone Collector", "Beat the Skeleton King.", "skeleton_king", 1, "pumpkin"],
	["west", "Sheriff in Town", "Clear the Wild West.", "world_west", 1, "cowboy"],
	["pirate", "Captain", "Clear the pirates' world.", "world_pirate", 1, "tricorn"],
	["desert", "Pharaoh", "Clear the desert world.", "world_desert", 1, "nemes"],
	["alien", "Abducted", "Clear the alien world.", "world_alien", 1, "antenna"],
	["party_4", "Full House", "Play a level with 4 players.", "party", 4, "tophat"],
	["party_12", "Party of Twelve", "Play a level with 12 players.", "party", 12, "sombrero"],
	["travel_10", "Frequent Flyer", "Fast travel 10 times.", "travels", 10, "wizard"],
	["pounds_200", "Pound It", "Ground pound 200 times.", "pounds", 200, "chef"],
	["powers_50", "Power Hungry", "Collect 50 power-ups.", "powerups", 50, "halo"],
	["secrets_5", "Treasure Hunter", "Find all 5 secret gifts.", "secrets", 5, "gold_crown"],
	["vault", "Crown Master", "Clear the secret Crown Vault.", "world_secret", 1, "gold_crown"],
	["battle_1", "Champion", "Win a Battle.", "battle_wins", 1, "horns"],
	# (added with the second batch of hats)
	["meadow", "Sunny Side Up", "Clear Sunny Meadows.", "world_meadow", 1, "sprout"],
	["frost", "Snowed In", "Clear Frost Peaks.", "world_frost", 1, "santa"],
	["spooky", "Things That Go Bump", "Clear Spooky Hollow.", "world_spooky", 1, "witch"],
	["chests_10", "Treasure Seeker", "Open 10 treasure chests.", "chests", 10, "tiara"],
	["battle_10", "Undefeated", "Win 10 Battles.", "battle_wins", 10, "laurel"],
	["walljumps_100", "Parkour", "Wall jump 100 times.", "wall_jumps", 100, "headphones"],
	["fireballs_25", "Hot Shot", "Knock out 25 enemies with fireballs.", "fireball_kos", 25, "firefighter"],
	["hammer_25", "Hammer Time", "Smash 25 bricks with thrown hammers.", "hammer_bricks", 25, "hardhat"],
	# (bots)
	["beep_boop", "Beep Boop", "Play a level with a bot.", "bots_party", 1, "robot"],
	["uprising", "Robot Uprising", "Play a level with 5 bots.", "bots_party", 5, "visor"],
	["little_robot", "My Little Robot", "Give a bot a name.", "bot_names", 1, "lampshade"],
	["bff", "Best Friends Forever", "Clear 25 levels with a bot along.", "bot_clears", 25, "windup"],
	["babysitter", "Babysitter", "Clear 5 levels with a Clumsy bot along.", "clumsy_clears", 5, "clown"],
	["skynet", "Skynet", "Clear a level with 3 Pro bots along.", "pro_bots", 3, "tinfoil"],
	["toaster", "Beaten by a Toaster", "Let a bot reach the goal first.", "bot_firsts", 1, "toaster"],
	["middle_mgmt", "Middle Management", "Signal your bots 25 times.", "bot_signals", 25, "floppy"],
	["micromanager", "Micromanager", "Signal your bots 250 times.", "bot_signals", 250, "police"],
	["cannonball", "Human Cannonball", "Get thrown by a bot 25 times.", "bot_tosses", 25, "aviator"],
	["trust_fall", "Trust Fall", "Get caught by a bot 10 times.", "bot_catches", 10, "bandana"],
	["bowling", "Bot Bowling", "Throw your bots 50 times.", "bot_bowled", 50, "bowler"],
	["overflow", "Stack Overflow", "Have 3 bots stacked on your head.", "bot_stack", 3, "gear"],
	["medic", "Robot Medic", "Get popped out of a bubble by a bot 10 times.", "bot_rescues", 10, "medic"],
	["reboot", "Have You Tried Rebooting?", "Pop your bots out of bubbles 25 times.", "bots_rescued", 25, "bulb"],
	["robot_army", "Robot Army", "Your bots stomp 100 enemies.", "bot_stomps", 100, "samurai"],
	["robo_quake", "Robo Quake", "Land 10 synced ground pounds with a bot.", "bot_syncs", 10, "cone"],
	["et_tu", "Et Tu, Bot?", "Get knocked out by a Rival bot.", "bot_betrayals", 1, "raincloud"],
	["terminated", "Terminated", "Knock out Rival bots 10 times.", "rival_kos", 10, "dish"],
	["fight_club", "Bot Fight Club", "See a Protector knock out a Rival.", "bot_brawls", 1, "mohawk"],
	["man_vs_machine", "Man vs. Machine", "Win a Battle with a bot in it.", "bot_battles", 1, "trophy"],
	["overlords", "Our New Overlords", "Let a bot win a Battle.", "bot_champs", 1, "mini_ufo"],
	["are_we_there", "Are We There Yet?", "Your bots warp to you 50 times.", "bot_warps", 50, "snail"],
	["finders", "Finders Keepers", "Your bots open 10 chests.", "bot_chests", 10, "nest"],
	["allowance", "Allowance", "Your bots collect 1,000 coins.", "bot_coins", 1000, "bucket"],
	# (the collectibles: seeds and golden sprouts)
	["seeds_25", "Green Thumb", "Find 25 seeds.", "seeds", 25, "flower_pot"],
	["golden_1", "Gold Rush", "Find a golden sprout.", "golden_sprouts", 1, "trophy"],
	["golden_8", "Midas Touch", "Find every world's golden sprout.", "golden_sprouts", 8, "laurel"],
]
const POPUP_TIME := 4.0

var stats: Dictionary = {}    # stat -> number
var done: Dictionary = {}     # achievement id -> true
var _queue: Array[String] = []
var _layer: CanvasLayer
var _card: Control
var _card_t := 0.0
var borrowed := false    # joined online: the host's save's achievements (use_host), never written here
var _own_done: Dictionary = {}   # this machine's own save's, while borrowed (its hats stay on)
var _dirty := false      # counts changed since the last write (written every couple of seconds)
var _flush_t := 0.0


func _ready() -> void:
	HitchLog.mark("achievements starts")
	reload()
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)


## The current save slot's achievements (Session.use_slot calls it after a switch).
func reload() -> void:
	stats = {}
	done = {}
	_dirty = false
	borrowed = false
	_own_done = {}
	var cfg := ConfigFile.new()
	if Session.load_cfg(cfg, Session.save_path) == OK:
		stats = cfg.get_value("achievements", "stats", {})
		done = cfg.get_value("achievements", "done", {})
	if Session.save_slot == Session.DEV_SLOT:  # (the DEV slot: every achievement, so every hat they give)
		for a in LIST:
			done[a[0]] = true
			stats[a[3]] = maxf(float(stats.get(a[3], 0.0)), float(a[4]))
	for w: Dictionary in Session.WORLDS:  # a world cleared before it had an achievement of its own
		var stat := "world_" + str(w.get("key", ""))
		if w.has("key") and Session.stats.has((w.levels as Array).back()) and float(stats.get(stat, 0.0)) < 1.0:
			stats[stat] = 1.0
			_check(stat)


## Joined online: the host's save's achievements from now on (its counts and unlocks, as the round's start
## carries them). Every machine counts the same things in a round (they all run it), so a guest's copy keeps
## up with the host's; it's never written to this machine's own save.
func use_host(host_stats: Dictionary, host_done: Dictionary) -> void:
	if not borrowed:
		_flush()  # (this machine's own counts, written before they're set aside)
		_own_done = done.duplicate()
	borrowed = true
	_dirty = false
	stats = host_stats.duplicate()
	done = host_done.duplicate()


## The slot in play was wiped: start the achievements over too (nothing written).
func forget() -> void:
	stats = {}
	done = {}
	_dirty = false


## Writes any unsaved counts now (before switching slots).
func flush() -> void:
	_flush()


## Something happened `n` more times.
func add(stat: String, n := 1) -> void:
	stats[stat] = float(stats.get(stat, 0.0)) + n
	_check(stat)


## A stat that's a best ("most players in one level"): keep the highest.
func reach(stat: String, value: float) -> void:
	if value <= float(stats.get(stat, 0.0)):
		return
	stats[stat] = value
	_check(stat)


func _check(stat: String) -> void:
	var any := false
	for a in LIST:
		if a[3] == stat and not done.has(a[0]) and float(stats.get(stat, 0.0)) >= float(a[4]):
			done[a[0]] = true
			any = true
			_queue.append(a[0])
			unlocked.emit(a[0])
	_save(any)


func _save(now := false) -> void:
	if not Session.persist or borrowed:
		return
	_dirty = true
	if now:
		_flush()



func _flush() -> void:
	if not _dirty or not Session.persist or borrowed:
		return
	_dirty = false
	var cfg := ConfigFile.new()
	if not Session.open_save(cfg):
		_dirty = true  # (try again later: never write over a save that won't read)
		return
	cfg.set_value("achievements", "stats", stats)
	cfg.set_value("achievements", "done", done)
	Session.write_save(cfg)


func _exit_tree() -> void:
	_flush()


func is_done(id: String) -> bool:
	return done.has(id)


func entry(id: String) -> Array:
	for a in LIST:
		if a[0] == id:
			return a
	return []


## [now, goal] for an achievement.
func progress(id: String) -> Vector2:
	var a := entry(id)
	if a.is_empty():
		return Vector2.ZERO
	return Vector2(minf(float(stats.get(a[3], 0.0)), float(a[4])), float(a[4]))


## Hat indices anyone on this machine may wear (Hats), in the generated order.
func unlocked_hats() -> Array[int]:
	var out: Array[int] = []
	for a in LIST:
		if done.has(a[0]) or _own_done.has(a[0]):  # (on a friend's save: your own hats still yours)
			var i := Hats.index_of(a[5])
			if i >= 0 and not out.has(i):
				out.append(i)
	out.sort()
	return out


## The next hat (dir +1 / -1) after `current` among the unlocked ones and "no hat" (-1).
func cycle_hat(current: int, dir: int) -> int:
	var options: Array[int] = [-1]
	options.append_array(unlocked_hats())
	var at := options.find(current)
	return options[wrapi((at if at >= 0 else 0) + dir, 0, options.size())]


# --- the popup -----------------------------------------------------------------

func _process(delta: float) -> void:
	_flush_t += delta
	if _flush_t > 2.0:
		_flush_t = 0.0
		_flush()
	if _card != null:
		_card_t += delta
		var k := _card_t
		var slide := 1.0 - (1.0 - minf(k / 0.3, 1.0)) ** 3
		var out := clampf((k - (POPUP_TIME - 0.35)) / 0.35, 0.0, 1.0)
		var view := DisplayLayout.viewport_size(self)
		# its resting place: the bottom-right corner, moved clear of the HUD (hint bars, player cards)
		var rest := UiDodge.place(_card, Vector2(view.x - _card.size.x - 24, view.y - _card.size.y - 24), _card.size)
		_card.position = Vector2(rest.x, lerpf(view.y, rest.y, slide * (1.0 - out)))
		if k > POPUP_TIME:
			_card.queue_free()
			_card = null
	elif not _queue.is_empty():
		_show(_queue.pop_front())


func _show(id: String) -> void:
	var a := entry(id)
	if a.is_empty():
		return
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.07, 0.12, 0.96)
	st.border_color = Color(1.0, 0.82, 0.25)
	st.set_border_width_all(2)
	st.border_width_left = 8
	st.set_corner_radius_all(12)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	row.add_child(badge(Hats.index_of(a[5]), 72, true))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	for line in [["ACHIEVEMENT UNLOCKED", 24, Color(1.0, 0.82, 0.25)], [a[1], 36, Color.WHITE],
			["New hat: %s" % Hats.name_of(Hats.index_of(a[5])), 24, Color(0.75, 0.85, 1.0)]]:
		var l := Hud.pixel_label(line[1], line[2])
		l.text = line[0]
		col.add_child(l)
	_layer.add_child(panel)
	panel.size = panel.get_combined_minimum_size()
	var view := DisplayLayout.viewport_size(self)
	panel.position = Vector2(view.x - panel.size.x - 24, view.y)
	_card = panel
	_card_t = 0.0
	Sfx.play(&"secret")


## A round gold medallion with the reward hat on it (greyed and locked when not earned).
static func badge(hat: int, px: float, earned: bool) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(px, px)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var disc := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.95, 0.72, 0.2) if earned else Color(0.22, 0.24, 0.32)
	st.border_color = Color(1.0, 0.95, 0.7) if earned else Color(0.4, 0.42, 0.5)
	st.set_border_width_all(3)
	st.set_corner_radius_all(int(px * 0.5))
	disc.add_theme_stylebox_override("panel", st)
	disc.size = Vector2(px, px)
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(disc)
	var icon := TextureRect.new()
	icon.texture = Hats.texture(hat)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = Vector2(px, px) * 0.8
	icon.position = Vector2(px, px) * 0.1
	icon.modulate = Color.WHITE if earned else Color(0.1, 0.1, 0.15, 0.85)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	return holder
