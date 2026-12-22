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
		"bot_remove":
			for i in range(Session.roster.size() - 1, -1, -1):
				if BotBrain.is_bot(int(Session.roster[i].device)):
					on.drop_out(int(Session.roster[i].slot))
					break
		"bot_set":
			var s := slot_of(1, int(ev.get("device", -1)))
			if s >= 0:
				BotsPage.set_fields(on, s, int(ev.get("owners", 0)), int(ev.get("skill", 5)), int(ev.get("traits", 0)),
					int(ev.get("warp", BotBrain.WARP_DEFAULT)))
		"bot_team":
			var s := slot_of(1, int(ev.get("device", -1)))
			if s >= 0:
				BotsPage.set_team(on, s, int(ev.get("team", 0)))
		"bot_hat":
			var s := slot_of(1, int(ev.get("device", -1)))
			if s >= 0:
				BotsPage.next_hat(on, s)
		"bot_name":
			var s := slot_of(1, int(ev.get("device", -1)))
			if s >= 0:
				var e := BotsPage._entry_in(s)
				e.name = Session.clean_name(str(ev.get("name", "")))
				BotsPage._remember(e)
				on.on_cosmetics_changed(s)
