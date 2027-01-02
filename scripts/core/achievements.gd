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

# id, name, how to get it, the stat it counts, the goal, what it unlocks: a hat's id, "costume:id" or "trail:id"
# (those costumes and trails are only earned: the shop doesn't sell them, nor do chests hold them)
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
	# (the collectibles: seeds and the hidden pets)
	["seeds_25", "Green Thumb", "Find 25 seeds.", "seeds", 25, "flower_pot"],
	["golden_1", "Hide and Seek", "Find a world's hidden pet.", "golden_sprouts", 1, "trophy"],
	["golden_8", "Nobody Left Behind", "Find every world's hidden pet.", "golden_sprouts", 8, "laurel"],
	# (costumes and trails to earn)
	["clear_10", "Getting Around", "Clear 10 levels.", "clears", 10, "costume:explorer"],
	["clear_50", "Trailblazer", "Clear 50 levels.", "clears", 50, "trail:comet"],
	["clear_100", "World Traveller", "Clear 100 levels.", "clears", 100, "costume:royal"],
	["stomp_150", "Heavy Boots", "Stomp 150 enemies.", "stomps", 150, "trail:footprints"],
	["stomp_1000", "Stampede", "Stomp 1,000 enemies.", "stomps", 1000, "costume:dino"],
	["coins_1500", "Piggy Bank", "Collect 1,500 coins.", "coins", 1500, "trail:coins"],
	["coins_10000", "Golden Touch", "Collect 10,000 coins.", "coins", 10000, "costume:golden"],
	["throws_200", "Air Mail", "Throw your friends 200 times.", "throws", 200, "trail:feathers"],
	["catches_100", "Safe Hands", "Catch 100 passes from a friend.", "catches", 100, "costume:jersey"],
	["sync_100", "Perfect Rhythm", "Land 100 synced ground pounds.", "syncs", 100, "trail:rings"],
	["sprouts_25", "Shepherd", "Rescue 25 sprouts.", "sprouts", 25, "trail:paws"],
	["sprouts_75", "Good Shepherd", "Rescue 75 sprouts.", "sprouts", 75, "costume:bunny"],
	["medals_25", "Crown Collector", "Find 25 crowns.", "medals", 25, "trail:crowns"],
	["medals_60", "Royal Flush", "Find 60 crowns.", "medals", 60, "costume:tuxedo"],
	["bosses_10", "Boss Rush", "Beat 10 bosses.", "bosses", 10, "costume:superhero"],
	["travel_50", "Jet Set", "Fast travel 50 times.", "travels", 50, "costume:astronaut"],
	["pounds_500", "Shock Wave", "Ground pound 500 times.", "pounds", 500, "trail:shards"],
	["pounds_1500", "Meteor", "Ground pound 1,500 times.", "pounds", 1500, "costume:magma"],
	["powers_150", "Supercharged", "Collect 150 power-ups.", "powerups", 150, "trail:zap"],
	["chests_30", "Deep Pockets", "Open 30 treasure chests.", "chests", 30, "trail:diamonds"],
	["battle_5", "Contender", "Win 5 Battles.", "battle_wins", 5, "costume:luchador"],
	["walljumps_300", "Shadow Step", "Wall jump 300 times.", "wall_jumps", 300, "costume:shadow"],
	["fireballs_75", "Firestarter", "Knock out 75 enemies with fireballs.", "fireball_kos", 75, "trail:embers"],
	["seeds_75", "Gardener", "Find 75 seeds.", "seeds", 75, "trail:flowers"],
	["golden_4", "Sharp Eyes", "Find 4 hidden pets.", "golden_sprouts", 4, "trail:glitter"],
	["party_8", "Block Party", "Play a level with 8 players.", "party", 8, "trail:confetti"],
	["crew_3", "Robot Crew", "Play a level with 3 bots.", "bots_party", 3, "trail:binary"],
	# (the day's challenges, the team's goals, kindness, Remix mode, Party Night and the islands' visitors)
	["daily_3", "Good Start", "Finish 3 of the day's challenges.", "daily", 3, "costume:confetti"],
	["daily_30", "Day by Day", "Finish 30 of the day's challenges.", "daily", 30, "costume:sunrise"],
	["team_2", "Team Effort", "Finish 2 team goals.", "team_goals", 2, "costume:crew"],
	["team_10", "All Together Now", "Finish 10 team goals.", "team_goals", 10, "costume:patchwork"],
	["kind_10", "Good Neighbour", "Do 10 kind things for a friend: free them from a bubble, carry them, catch them, share a power-up.", "kindness", 10, "costume:heartsuit"],
	["kind_100", "Love One Another", "Do 100 kind things for a friend.", "kindness", 100, "costume:shepherd"],
	["remix_3", "Remixer", "Earn 3 Remix badges.", "remix_badges", 3, "costume:moonwalker"],
	["remix_25", "Mix Master", "Earn 25 Remix badges.", "remix_badges", 25, "costume:prism"],
	["night_1", "Life of the Party", "Win a Party Night.", "night_wins", 1, "costume:disco"],
	["night_10", "Party Legend", "Win 10 Party Nights.", "night_wins", 10, "costume:champion"],
	["runaway_3", "Golden Chase", "Catch 3 golden runaways on the islands.", "runaways", 3, "costume:gilded"],
	["wares_3", "Well Travelled", "Buy 3 things from the travelling shopkeeper.", "wares", 3, "costume:traveller"],
	["pet_kid", "Growing Up", "Grow a pet up to level 10.", "pet_level", 10, "costume:keeper"],
	["pet_golden", "Heart of Gold", "Grow a pet up to Golden, level 35.", "pet_level", 35, "costume:goldheart"],
	["pet_rainbow", "Every Colour", "Grow a pet up to Rainbow, level 50.", "pet_level", 50, "costume:rainbowpal"],
	["pet_crystal", "Crystal Clear", "Grow a pet up to Crystal, level 65.", "pet_level", 65, "fishbowl"],
	["pet_starry", "Written in the Stars", "Grow a pet up to Starry, level 80.", "pet_level", 80, "trail:planets"],
	["pet_heavenly", "All It Can Be", "Grow a pet up to Heavenly, level 100.", "pet_level", 100, "trail:fireworks"],
	["digs_10", "Good Nose", "Dig up 10 buried treasures your pets sniffed out.", "digs", 10, "detective"],
	["digs_100", "Buried Treasure", "Dig up 100 buried treasures.", "digs", 100, "sailor"],
	["play_25", "Playmate", "Play with the pets at the Pet Sanctuary 25 times.", "pet_play", 25, "duck"],
	["party_10", "Ring the Bell", "Call everyone to the plaza at the Pet Sanctuary 10 times.", "pet_parties", 10, "ice_cream"],
	["buddies_10", "Buddy System", "Clear 10 levels with a bot along.", "bot_clears", 10, "costume:robot"],
]
const POPUP_TIME := 4.0

var stats: Dictionary = {}    # stat -> number
var done: Dictionary = {}     # achievement id -> true
var _queue: Array = []  # achievement ids, and announce()'s [heading, name, line under it, picture]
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
	Goals.load_save()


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
	for a in LIST:  # (counted already, before the achievement was there: earned, with no card for each)
		if not done.has(a[0]) and float(stats.get(a[3], 0.0)) >= float(a[4]):
			done[a[0]] = true
			_dirty = true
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
	PetGrowth.flush()
	_flush()


## Written now, changed counts or not (Goals keeps its own in the same file).
func touch() -> void:
	_dirty = true
	_flush()


## A card like an achievement's, in turn with them (a challenge done, a team goal, a thank-you).
func announce(head: String, name_: String, sub: String, icon: String) -> void:
	_queue.append([head, name_, sub, icon])


## Something happened `n` more times.
func add(stat: String, n := 1) -> void:
	stats[stat] = float(stats.get(stat, 0.0)) + n
	_check(stat)
	Goals.count(stat, n)
	PetGrowth.count(stat, n)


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
	Goals.write(cfg)
	Session.write_save(cfg)


func _exit_tree() -> void:
	PetGrowth.flush()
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


## What achievement `a` unlocks: ["hat" | "costume" | "trail", its id].
static func reward(a: Array) -> Array:
	var r := str(a[5])
	return [r.get_slice(":", 0), r.get_slice(":", 1)] if r.contains(":") else ["hat", r]


static func reward_name(a: Array) -> String:
	var r := reward(a)
	match str(r[0]):
		"costume":
			return Costumes.name_of(r[1])
		"trail":
			return str(MapMenus.TRAILS[r[1]][0])
	return Hats.name_of(Hats.index_of(r[1]))


## Its picture: {texture, material, modulate}.
static func reward_icon(a: Array) -> Dictionary:
	var r := reward(a)
	match str(r[0]):
		"costume":
			return {texture = Costumes.icon(r[1])}
		"trail":
			return MiniPause.trail_icon(r[1], 0)
	return {texture = Hats.texture(Hats.index_of(r[1]))}


static var _by := {}  # "costume:id" / "trail:id" -> its achievement

## The achievement that unlocks this costume or trail ([]: none, it's bought or found).
static func gives(kind: String, id: String) -> Array:
	if _by.is_empty():
		for a: Array in LIST:
			if str(a[5]).contains(":"):
				_by[str(a[5])] = a
	return _by.get("%s:%s" % [kind, id], [])


## Is this costume or trail earned (in the save being played: the same on every machine online)?
func earned(kind: String, id: String) -> bool:
	var a := gives(kind, id)
	return not a.is_empty() and done.has(a[0])


## Hat indices anyone on this machine may wear (Hats), in the generated order. `shared`: only by the save being played,
## which every machine online has alike (what the shop goes by).
func unlocked_hats(shared := false) -> Array[int]:
	var out: Array[int] = []
	for a in LIST:
		if done.has(a[0]) or (not shared and _own_done.has(a[0])):  # (on a friend's save: your own hats still yours)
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
	PetGrowth.tick_save(delta)
	_flush_t += delta
	if _flush_t > 2.0:
		_flush_t = 0.0
		_dirty = _dirty or Goals.dirty()
		_flush()
	if _card != null:
		_card_t += delta
		var k := _card_t
		var slide := 1.0 - (1.0 - minf(k / 0.3, 1.0)) ** 3
		var out := clampf((k - (POPUP_TIME - 0.35)) / 0.35, 0.0, 1.0)
		var view := DisplayLayout.viewport_size(self)
		_card.position = Vector2((view.x - _card.size.x) * 0.5, lerpf(-_card.size.y, 0.0, slide * (1.0 - out)))  # (down from the top edge)
		if k > POPUP_TIME:
			_card.queue_free()
			_card = null
	elif _wait > 0.0:
		_wait -= delta
	elif not _queue.is_empty():
		_show(_queue.pop_front())


var _wait := 0.0  # (one's up among the HUD's notices: the next after it)


## At the top: in with the HUD's notices where there is a HUD, else (the lobby, a menu) a card of its own there.
func _show(what: Variant) -> void:
	var a: Array = entry(what) if what is String else []
	if a.is_empty() and what is String:
		return
	var says: Array = ["ACHIEVEMENT UNLOCKED", a[1], "New %s: %s" % [reward(a)[0], reward_name(a)]] if what is String else what
	var hud := Hud.current
	if is_instance_valid(hud) and hud.is_inside_tree() and hud.visible and not hud.is_queued_for_deletion():
		hud.award([[says[0], Color(1.0, 0.82, 0.25)], [says[1], Color.WHITE], [says[2], Color(0.75, 0.85, 1.0)]],
			badge(a, 56, true) if what is String else medallion({texture = Art.icon(str(what[3]))}, 56, true), POPUP_TIME)
		_wait = POPUP_TIME + 0.4
		Sfx.play(&"secret")
		return
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.07, 0.12, 0.96)
	st.border_color = Color(1.0, 0.82, 0.25)
	st.set_border_width_all(2)
	st.border_width_left = 8
	st.corner_radius_bottom_left = 12
	st.corner_radius_bottom_right = 12
	st.border_width_top = 0
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	row.add_child(badge(a, 72, true) if what is String else medallion({texture = Art.icon(str(what[3]))}, 72, true))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	for line in [[says[0], 24, Color(1.0, 0.82, 0.25)], [says[1], 36 if str(says[1]).length() < 26 else 26, Color.WHITE],
			[says[2], 24, Color(0.75, 0.85, 1.0)]]:
		var l := Hud.pixel_label(line[1], line[2])
		l.text = line[0]
		col.add_child(l)
	_layer.add_child(panel)
	panel.size = panel.get_combined_minimum_size()
	var view := DisplayLayout.viewport_size(self)
	panel.position = Vector2((view.x - panel.size.x) * 0.5, -panel.size.y)
	_card = panel
	_card_t = 0.0
	Sfx.play(&"secret")


## A round gold medallion with what achievement `a` unlocks on it (greyed and locked when not earned).
static func badge(a: Array, px: float, earned: bool) -> Control:
	return medallion(reward_icon(a), px, earned)


## ...with any picture on it ({texture, material}).
static func medallion(pic: Dictionary, px: float, earned: bool) -> Control:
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
	icon.texture = pic.get("texture")
	icon.material = pic.get("material")
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = Vector2(px, px) * 0.8
	icon.position = Vector2(px, px) * 0.1
	icon.modulate = Color.WHITE if earned else Color(0.1, 0.1, 0.15, 0.85)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	return holder
