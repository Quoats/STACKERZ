class_name Awards extends MapMenu

## The Achievements menu (both pause menus, and the lobby's Achievements screen): the goals first (today's challenges and the
## team's: Goals), then every achievement and every
## one-of-a-kind thing to find in one list (Collectables), a tab for each kind (LB / RB) and one for all of them.
## Only to look at: nothing in it changes the game. AwardsView draws it.

const COLS := 10
const TABS := [["Goals", ["Today's challenges", "Team goals"]], ["All", []], ["Achievements", ["Achievements"]], ["Crowns", ["Crowns"]], ["Seeds", ["Seeds"]],
	["Green coins", ["Green coins"]], ["Green crowns", ["Green crowns"]], ["Scrolls", ["Verse scrolls"]],
	["Fruit & armor", ["Fruit of the Spirit", "The Armor of God"]], ["Thank-yous", ["Thank-you stickers"]], ["Remix badges", ["Remix badges"]]]

var tab := 0
var _sels := {}  # tab -> where its cursor was
var _at := {}    # tab -> which of Collectables.list it shows


func title() -> String:
	return "%s's achievements" % Session.tag_of(slot)


func make_view() -> Control:
	return AwardsView.new(self)


## The places in Collectables.list the tab shows (what's listed never changes, only what's found).
func items(t := -1) -> Array:
	var on := tab if t < 0 else t
	if not _at.has(on):
		var l := Collectables.list(slot)
		var kinds: Array = TABS[on][1]
		_at[on] = range(l.size()).filter(func(i: int) -> bool: return kinds.has(l[i].group) or (kinds.is_empty() and not l[i].has("pay")))
	return _at[on]


## How many to a line: the goals are a list, the rest a grid.
func cols() -> int:
	return 1 if tab == 0 else COLS


func count() -> int:
	return items().size()


## The one under the cursor.
func entry() -> Dictionary:
	var it := items()
	return Collectables.list(slot)[it[clampi(sel, 0, it.size() - 1)]] if not it.is_empty() else {}


## How much of the tab is done: [have, all].
func progress() -> Vector2i:
	return Collectables.progress(slot, TABS[tab][1])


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
	var n := count()
	if n > 0 and (dx != 0 or dy != 0):
		sel = wrapi(sel + dx, 0, n) if dx != 0 else clampi(sel + dy * cols(), 0, n - 1)
		MapMenus.sfx(&"ui_move")
	return false
