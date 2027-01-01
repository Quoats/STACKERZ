class_name Awards extends MapMenu

## The Achievements menu (both pause menus, and the lobby's Achievements screen), a tab (LB / RB) for each kind of thing:
##   Goals .......... today's challenges and the team's (Goals): nothing to pick, just how far along they are
##   Achievements ... every one, and what it unlocks
##   Collection ..... the one-of-a-kind things to find: crowns, seeds, green coins, thank-yous, Remix badges
##   Faith .......... a verse, your good deeds and sins, the Armor of God, the fruit of the Spirit and the verse scrolls
## Only to look at: nothing in it changes the game. AwardsView draws it.

const COLS := 10
const GOALS := 0
const FAITH := 3
## [the tab, its sign (MenuGlyph), its colour, its sections: [heading, the groups in it (Collectables.GROUPS)]]
const TABS := [
	["Goals", "bounty", Color("#ff9a5a"), [["Today", ["Today's challenges"]], ["Your team", ["Team goals"]]]],
	["Achievements", "star", Color("#ffd23a"), [["", ["Achievements"]]]],
	["Collection", "chest", Color("#8fe08a"), [["Crowns", ["Crowns"]], ["Seeds", ["Seeds"]], ["Green coins and crowns", ["Green coins", "Green crowns"]],
		["Thank-you stickers", ["Thank-you stickers"]], ["Remix badges", ["Remix badges"]]]],
	["Faith", "cross", Color("#ffe9a8"), [["The Armor of God", ["The Armor of God"]], ["Fruit of the Spirit", ["Fruit of the Spirit"]],
		["Verse scrolls", ["Verse scrolls"]]]],
]

var tab := 0
var _sels := {}  # tab -> where its cursor was
var _parts := {} # tab -> sections()


func title() -> String:
	return "%s's achievements" % Session.tag_of(slot)


func make_view() -> Control:
	return AwardsView.new(self)


## The tab's sections: [{name, groups, items: places in Collectables.list}] (what's listed never changes, only what's found).
func sections(t := -1) -> Array:
	var on := tab if t < 0 else t
	if not _parts.has(on):
		var l := Collectables.list(slot)
		var out: Array = []
		for s: Array in TABS[on][3]:
			out.append({name = s[0], groups = s[1], items = range(l.size()).filter(func(i: int) -> bool: return (s[1] as Array).has(l[i].group))})
		_parts[on] = out
	return _parts[on]


## ...and everything in them, one after another (sel is a place in this).
func items(t := -1) -> Array:
	var out: Array = []
	for s: Dictionary in sections(t):
		out.append_array(s.items)
	return out


func count() -> int:
	return items().size()


## The one under the cursor.
func entry() -> Dictionary:
	var it := items()
	return Collectables.list(slot)[it[clampi(sel, 0, it.size() - 1)]] if not it.is_empty() else {}


## The groups the tab shows.
static func groups_of(t: int) -> Array:
	var out: Array = []
	for s: Array in TABS[t][3]:
		out.append_array(s[1])
	return out


## How much of the tab is done: [have, all].
func progress(t := -1) -> Vector2i:
	return Collectables.progress(slot, groups_of(tab if t < 0 else t))


## Each line of the grid, top to bottom: [the first place on it, how many]. A section starts a new one.
func rows() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at := 0
	for s: Dictionary in sections():
		var n: int = (s.items as Array).size()
		for k in range(0, n, COLS):
			out.append(Vector2i(at + k, mini(COLS, n - k)))
		at += n
	return out


## The cursor from `from`, a step along or a line up or down.
func moved(from: int, dx: int, dy: int) -> int:
	if dx != 0:
		return wrapi(from + dx, 0, count())
	var r := rows()
	for i in r.size():
		if from >= r[i].x and from < r[i].x + r[i].y:
			var to := clampi(i + dy, 0, r.size() - 1)
			return r[to].x + mini(from - r[i].x, r[to].y - 1)
	return 0


## The presses that take the cursor to `to` (a tap on it): lines first, then along.
func way_to(to: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var at := sel
	var r := rows()
	var line := func(k: int) -> int:
		for i in r.size():
			if k >= r[i].x and k < r[i].x + r[i].y:
				return i
		return 0
	while line.call(at) != line.call(to):
		var dy := signi(int(line.call(to)) - int(line.call(at)))
		out.append(Vector3(0, dy, 0))
		at = moved(at, 0, dy)
	for k in absi(to - at):
		out.append(Vector3(signi(to - at), 0, 0))
	return out


## A text version (for logs and tests).
func lines() -> Array:
	var pr := progress()
	var e := entry()
	return ["< %s >" % TABS[tab][0], "%d / %d" % [pr.x, pr.y],
		"" if e.is_empty() else "%s (%d / %d): %s" % [e.name, e.have, e.need, e.desc]]


func step(f: InputFrame) -> bool:
	if f.just(InputFrame.PREV) or f.just(InputFrame.NEXT):
		_sels[tab] = sel
		tab = wrapi(tab + (1 if f.just(InputFrame.NEXT) else -1), 0, TABS.size())
		sel = int(_sels.get(tab, 0))
		_axis = 0
		_side = 0
		MapMenus.sfx(&"ui_move")
		return false
	if _back(f):
		MapMenus.sfx(&"ui_back")
		return true
	var dx := _horizontal(f)
	var dy := _vertical(f)
	if tab != GOALS and count() > 0 and (dx != 0 or dy != 0):
		sel = moved(sel, dx, dy)
		MapMenus.sfx(&"ui_move")
	return false
