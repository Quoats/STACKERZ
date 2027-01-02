class_name RosterEvents extends RefCounted

## Online, the roster changes mid-round - someone drops in, a bot joins, leaves or changes - on every
## machine at the start of the same tick (Net.roster_event: the host picks it). `on` is the running
## World or WorldMap: it has players, drop_in(device, peer, wire), drop_out(slot) and on_cosmetics_changed.
## Players are found by their machine and controller (bots: their device), since slots move when someone
## leaves.

static func slot_of(peer: int, device: int) -> int:
	for e in Session.roster:
		if int(e.device) == device and (BotBrain.is_bot(device) or int(e.get("peer", 1)) == peer):
			return int(e.slot)
	return -1


static func apply(on: Node, ev: Dictionary) -> void:
	var op := str(ev.get("op", ""))
	match op:
		"join", "bot_add", "bot_dup":
			var q = on.drop_in(int(ev.device), int(ev.peer), int(ev.wire))
			if q == null:
				return
			var e := BotsPage._entry_in(q.slot)
			if op == "join":
				e.name = Session.clean_name(str(ev.get("name", "")))
				on.on_cosmetics_changed(q.slot)
			else:
				BotsPage.make_bot(on, q)
				var src := slot_of(1, int(ev.get("src", -1)))
				if op == "bot_dup" and src >= 0:
					BotsPage.copy_bot(on, BotsPage._entry_in(src), e)
				elif op == "bot_add" and ev.has("traits"):  # (a saved one)
					BotsPage.set_preset(on, q.slot, ev)
			Net.roster_joined(e)
		"sin":  # (unkind words in chat: a dark deed, on this tick on every machine)
			MapFaith.sin_event(on, int(ev.get("slot", -1)), str(ev.get("why", "")), bool(ev.get("light", false)))
		"pet":  # (a secret pet's name said in chat: everyone playing gets it)
			var v := int(ev.get("v", -1))
			if Followers.code_pet(v):
				Net.pet_met.emit(v, Session.find_for_all("pets", v))
		"travel":  # (the full map's fast travel: everyone off to that island, on the same tick everywhere)
			if on.has_method("map_travel"):
				on.map_travel(str(ev.get("map", "")))
		"leave":
			var s := slot_of(int(ev.get("peer", 1)), int(ev.get("device", -1)))
			if s >= 0:
				on.drop_out(s)
		"bot_remove":  # (the one asked for, or the newest)
			var s := slot_of(1, int(ev.device)) if ev.has("device") else Session.seats_of(Session.roster).rfind(true)
			if s >= 0:
				on.drop_out(s)
		"bot_things":  # (someone who manages it goes through its things: like their own inventory, on every machine)
			var s := slot_of(1, int(ev.get("device", -1)))
			var who := slot_of(int(ev.get("peer", 1)), int(ev.get("by", -100)))
			if s >= 0 and who >= 0 and BotBrain.answers_to(int(BotsPage._entry_in(s).get("bot_owners", 0)), who) and not on._own.is_open(who):
				var bot := int(ev.device)
				on._mini.close(who)
				on._own.open(MapMenus.Inventory.new(on, s, who, clampi(int(ev.get("tab", 0)), 0, MapMenus.Inventory.Tab.size() - 1)))
				if on._mini.is_local(who):
					on._own.after[who] = func() -> void: on._net_bots.open(who, bot)  # (then back to the page it came from)
		"bot_set":
			var s := slot_of(1, int(ev.get("device", -1)))
			if s >= 0:
				BotsPage.set_fields(on, s, int(ev.get("owners", 0)), int(ev.get("skill", 5)), int(ev.get("traits", 0)),
					int(ev.get("warp", BotBrain.WARP_DEFAULT)), ev.get("learn"))
		"bot_learn":  # (a level 10 bot changes a trait of its own)
			BotLearn.apply(on, ev)
		"bot_preset":
			var s := slot_of(1, int(ev.get("device", -1)))
			if s >= 0:
				BotsPage.set_preset(on, s, ev)
		"bot_team":
			var s := slot_of(1, int(ev.get("device", -1)))
			if s >= 0:
				if bool(ev.get("own", false)):  # (its own idea: BotBonds)
					BotsPage.changed_sides(on, s, int(ev.get("team", 0)))
				else:
					BotsPage.set_team(on, s, int(ev.get("team", 0)))
		"bot_name":
			var s := slot_of(1, int(ev.get("device", -1)))
			if s >= 0:
				var e := BotsPage._entry_in(s)
				e.name = Session.clean_name(str(ev.get("name", "")))
				BotsPage._remember(e)
				on.on_cosmetics_changed(s)
