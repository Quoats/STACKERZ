class_name Remix extends RefCounted

## Remix mode: a level already cleared, played again with a twist, for a badge (one for each level and twist, Session.remixes).
## The twist runs for that round only (Session.twist, "" the rest of the time), in the level and its 3D parts alike.

const LIST := {
	"moon": ["Low gravity", "Everyone jumps high and comes down slowly.", Color(0.42, 0.45, 0.85)],
	"giant": ["Giants", "Everyone's huge, and small enemies are bowled over just by walking into them.", Color(0.85, 0.45, 0.3)],
	"stack": ["All in a stack", "Everyone starts as one stack. Reach the goal as a stack for the badge.", Color(0.3, 0.7, 0.45)],
	"speedy": ["Double speed", "Everyone runs much faster.", Color(0.95, 0.6, 0.2)],
	"hunted": ["Hunted", "The enemies have noticed you: they come after you from far away.", Color(0.65, 0.3, 0.7)],
	"icy": ["Slippery", "All the ground is ice.", Color(0.35, 0.7, 0.9)],
}
const MOON_GRAV := 0.55
const SPEEDY := 1.45
const GIANT := 1.7           # how big they're drawn (their box stays the usual one: every gap still fits)
const HUNT_SIGHT := 2.2      # in 3D: how much further enemies notice you
const TOWER := 6             # a starting stack is this many at most
const BADGE_COINS := 40      # a new badge pays everyone this...
const AGAIN_COINS := 10      # ...and doing it again this


static func ids() -> Array:
	return LIST.keys()


static func name_of(id: String) -> String:
	return str((LIST.get(id, ["?"]) as Array)[0])


static func words_of(id: String) -> String:
	return str((LIST.get(id, ["", ""]) as Array)[1])


static func colour_of(id: String) -> Color:
	return (LIST.get(id, ["", "", Color.GRAY]) as Array)[2]


static func bit(id: String) -> int:
	return 1 << maxi(ids().find(id), 0)


static func on(id: String) -> bool:
	return Session.twist == id
