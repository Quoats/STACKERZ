class_name Costumes

## Wearable costumes (bought at the shop or found in crystal chests, worn from the
## inventory's Costumes tab, like hats and trails). A costume dresses body parts:
## tools/make_figures.py renders a parts sheet beside each material sheet (which
## part a pixel is, how far along it, how much it faces the front), and the look
## shader (SpriteLibrary) paints each part in the costume's colours and pattern,
## so it follows every frame of every animation, in the levels and on the map.
## A part the costume leaves alone keeps the player's own look; "look" as a
## colour does that too, inside a pattern (a ninja's eye slit).
##
## A costume: [id, name, price, entries]. An entry dresses a group of parts:
##   [group, colour, pattern = "solid", second colour = "look", flags = ""]
## later entries win. Patterns (Costumes.PATTERNS): solid, stripes (rings along
## the part), cuff (its far end: a glove's cuff, a boot's top), base (its near
## end), front (the side facing forward: a shirt front, a belly patch, a visor),
## back, dots, check, belt (a band round its middle), zigzag, fade (a gradient
## along it). Flags: "metal" (shines like metal), "glow" (lit from inside), and a
## number: the pattern's scale (stripe count, band width...).

## Part ids (make_figures.py PART_*: the parts sheet stores id * 20 in red).
const HEAD := 1
const NECK := 2
const CHEST := 3
const BELLY := 4
const HIPS := 5
const THIGH := 6
const SHIN := 7
const FOOT := 8
const UPPER := 9
const FORE := 10
const HAND := 11
const PARTS := 12  # (index 0 unused)

const GROUPS := {
	"head": [HEAD], "neck": [NECK], "chest": [CHEST], "belly": [BELLY], "hips": [HIPS], "thigh": [THIGH],
	"shin": [SHIN], "foot": [FOOT], "upper": [UPPER], "fore": [FORE], "hand": [HAND],
	"helmet": [HEAD, NECK], "torso": [CHEST, BELLY], "shirt": [CHEST, BELLY, UPPER], "top": [CHEST, BELLY, UPPER, FORE],
	"arms": [UPPER, FORE], "pants": [HIPS, THIGH, SHIN], "shorts": [HIPS, THIGH], "legs": [THIGH, SHIN],
	"boots": [FOOT], "tall_boots": [SHIN, FOOT], "gloves": [HAND], "long_gloves": [FORE, HAND],
	"suit": [NECK, CHEST, BELLY, HIPS, THIGH, SHIN, UPPER, FORE],
	"all": [HEAD, NECK, CHEST, BELLY, HIPS, THIGH, SHIN, FOOT, UPPER, FORE, HAND],
}
const PATTERNS := {"solid": 0, "stripes": 1, "cuff": 2, "base": 3, "front": 4, "dots": 5, "check": 6, "belt": 7,
	"zigzag": 8, "fade": 9, "back": 10}
const PRICE := 250
## Patterns the 3D figures build as real shapes (gear()) instead of painting.
const SHAPED := [2, 3, 4, 7, 10]
## The live 3D figures wear more than paint: gear() turns a costume's cuffs, belts,
## visors, chest plates and metal into shapes on the rig, and these add what makes
## each one what it is. [kind, part, along, forward, side, [size x, y, z], colour, flags]:
## kind sphere / box / cone (pointing along +y, or "back" / "front" / "out" in flags)
## or cape; "along" 0..1 up the part, forward and side in rig units from its centre;
## flags: mirror (both sides), metal, glow.
const EXTRAS := {
	"knight": [["sphere", UPPER, 0.08, 0.0, 0.0, [3.4, 2.8, 3.4], "#c8ced8", "metal"], ["cone", HEAD, 1.0, -1.0, 0.0, [1.4, 7.0, 1.4], "#c8323c", "back"],
		["box", BELLY, 0.45, 4.0, 0.0, [1.0, 3.0, 3.0], "#d8b84a", "metal"]],
	"astronaut": [["box", CHEST, 0.2, -6.0, 0.0, [3.6, 10.0, 8.0], "#d0d4dc", ""], ["box", CHEST, 0.35, -8.2, 0.0, [1.0, 5.0, 5.0], "#3a6ad8", ""],
		["sphere", CHEST, 0.9, 0.0, 0.0, [4.4, 1.6, 4.4], "#b8bcc8", "metal"]],
	"pirate": [["cape", CHEST, 0.9, -5.0, 0.0, [9.0, 21.0, 0.0], "#7a1820", ""], ["box", BELLY, 0.45, 4.2, 0.0, [0.8, 2.4, 2.4], "#f2c632", "metal"]],
	"superhero": [["cape", CHEST, 0.9, -5.0, 0.0, [11.0, 30.0, 0.0], "#d8323c", ""]],
	"skeleton": [["sphere", CHEST, 0.45, 2.6, 0.0, [2.2, 4.4, 4.4], "#f2f0e2", ""], ["sphere", HIPS, 0.4, 0.0, 0.0, [3.0, 2.0, 4.3], "#f2f0e2", ""]],
	"zebra": [["cone", HEAD, 0.95, -1.5, 2.4, [1.2, 3.8, 1.2], "#16161c", "mirror"]],
	"tiger": [["sphere", HEAD, 0.95, 0.0, 3.2, [1.7, 1.7, 1.1], "#ff9a2a", "mirror"], ["cone", HIPS, 0.3, -5.0, 0.0, [1.3, 13.0, 1.3], "#ff9a2a", "back"]],
	"bee": [["sphere", CHEST, 0.45, -5.5, 3.8, [0.8, 6.5, 3.8], "#e0f4ff", "mirror"], ["cone", HEAD, 0.95, 0.6, 1.6, [0.7, 5.0, 0.7], "#2a2218", "mirror"],
		["cone", HIPS, 0.1, -3.8, 0.0, [1.5, 4.0, 1.5], "#2a2218", "back"]],
	"ladybug": [["sphere", CHEST, 0.2, -2.8, 0.0, [3.6, 9.0, 5.2], "#d8323c", ""], ["cone", HEAD, 0.95, 0.5, 1.8, [0.6, 4.0, 0.6], "#16161c", "mirror"]],
	"cow": [["cone", HEAD, 0.9, 0.0, 3.6, [1.0, 3.8, 1.0], "#e8dcc0", "mirror out"], ["sphere", HEAD, 0.3, 3.8, 0.0, [1.6, 1.8, 2.8], "#ff9ab0", ""]],
	"chef": [["sphere", HEAD, 1.0, 0.0, 0.0, [4.8, 3.4, 4.8], "#f8f8f8", ""], ["box", CHEST, 0.45, 4.5, 0.0, [0.7, 5.0, 1.2], "#d8d8e0", ""]],
	"firefighter": [["box", CHEST, 0.15, -6.0, 0.0, [3.4, 11.0, 5.0], "#e8e048", ""], ["sphere", HEAD, 0.9, 0.0, 0.0, [5.8, 2.4, 5.2], "#d8323c", ""]],
	"police": [["box", BELLY, 0.45, 4.2, 0.0, [0.8, 2.2, 2.6], "#c8c8d0", "metal"]],
	"robot": [["box", UPPER, 0.1, 0.0, 0.0, [4.4, 3.4, 4.4], "#7a828e", "metal"], ["cone", HEAD, 1.0, 0.0, 2.0, [0.5, 5.0, 0.5], "#4ad8ff", "mirror glow"],
		["box", HIPS, 0.5, 0.0, 0.0, [7.0, 3.0, 8.6], "#6a7078", "metal"]],
	"diver": [["sphere", HEAD, 0.5, 0.0, 0.0, [6.2, 6.0, 6.2], "#c8843a", "metal"], ["sphere", HEAD, 0.5, 4.8, 0.0, [2.0, 3.0, 3.0], "#9ad8e8", "metal"],
		["box", CHEST, 0.15, -6.0, 0.0, [3.4, 11.0, 6.0], "#8a6a3a", "metal"]],
	"mummy": [["cone", BELLY, 0.2, -4.0, 2.0, [1.0, 7.0, 0.5], "#e8dcb8", "back"]],
	"ghost": [["cone", HIPS, 0.9, 0.0, 0.0, [7.0, 16.0, 7.0], "#f4f6ff", "down"]],
	"snowsuit": [["cape", CHEST, 0.95, -4.8, 2.4, [3.0, 13.0, 0.0], "#d8323c", ""], ["sphere", HEAD, 0.9, 0.0, 0.0, [5.0, 2.4, 5.0], "#3a8ad8", ""]],
	"cowpoke": [["box", BELLY, 0.45, 4.0, 0.0, [0.8, 2.2, 3.0], "#f2c632", "metal"], ["box", THIGH, 0.5, 0.0, 0.0, [5.4, 9.0, 5.4], "#8a5a2a", ""]],
	"sailor": [["box", CHEST, 0.85, -3.6, 0.0, [1.2, 6.0, 8.0], "#2a3a8a", ""]],
	"tuxedo": [["sphere", CHEST, 0.95, 3.6, 1.6, [0.8, 1.2, 1.6], "#d8323c", "mirror"], ["cape", BELLY, 0.1, -4.6, 0.0, [7.0, 15.0, 0.0], "#14141c", ""]],
	"clown": [["sphere", CHEST, 0.98, 0.0, 0.0, [6.4, 2.0, 6.4], "#ff9ac8", ""], ["sphere", HEAD, 0.4, 4.4, 0.0, [1.6, 1.6, 1.6], "#d8323c", ""]],
	"neon": [["box", CHEST, 0.2, -5.2, 0.0, [1.6, 8.0, 4.0], "#4affd8", "glow"]],
	"karate": [["cape", BELLY, 0.5, -4.4, 1.6, [2.0, 12.0, 0.0], "#16161c", ""]],
	"luchador": [["cape", HEAD, 0.2, -4.6, 0.0, [5.0, 12.0, 0.0], "#d8323c", ""]],
	"frog": [["sphere", HEAD, 0.95, 1.6, 2.6, [1.9, 1.9, 1.9], "#f4f6fa", "mirror"], ["sphere", HEAD, 0.98, 3.0, 2.6, [0.8, 0.8, 0.8], "#14141c", "mirror"]],
	"dino": [["cone", CHEST, 0.9, -5.0, 0.0, [1.5, 5.0, 1.0], "#ffb02a", "back"], ["cone", CHEST, 0.2, -5.0, 0.0, [1.7, 5.5, 1.0], "#ffb02a", "back"],
		["cone", BELLY, 0.3, -4.6, 0.0, [1.6, 5.0, 1.0], "#ffb02a", "back"], ["cone", HEAD, 0.9, -4.0, 0.0, [1.2, 4.0, 1.0], "#ffb02a", "back"],
		["cone", HIPS, 0.2, -4.0, 0.0, [2.0, 13.0, 2.0], "#5ac84a", "back"]],
	"penguin": [["cone", HEAD, 0.4, 3.8, 0.0, [1.3, 3.6, 1.3], "#ffb02a", "front"], ["sphere", UPPER, 0.5, 0.0, 0.0, [2.2, 7.0, 1.4], "#1a1a2a", ""]],
	"bunny": [["sphere", HEAD, 1.0, -0.6, 2.2, [1.4, 7.0, 1.0], "#f4f0f4", "mirror"], ["sphere", HEAD, 1.0, 0.1, 2.2, [0.7, 5.0, 0.5], "#ffb0c8", "mirror"],
		["sphere", HIPS, 0.3, -4.6, 0.0, [2.4, 2.4, 2.4], "#ffffff", ""]],
	"fox": [["cone", HEAD, 0.9, 0.0, 3.0, [1.6, 4.4, 1.0], "#ff8a2a", "mirror"], ["cone", HIPS, 0.3, -5.0, 0.0, [2.6, 14.0, 2.6], "#ff8a2a", "back"],
		["sphere", HEAD, 0.35, 3.6, 0.0, [1.6, 1.5, 2.2], "#f8f0e8", ""]],
	"wizard": [["cone", HIPS, 1.0, 0.0, 0.0, [8.0, 24.0, 8.0], "#5a3a8a", "down"], ["box", HIPS, 0.9, 0.0, 0.0, [0.8, 1.4, 8.0], "#ffd23a", ""]],
	"vampire": [["cape", CHEST, 0.9, -5.0, 0.0, [12.0, 34.0, 0.0], "#a8202a", ""], ["box", CHEST, 0.95, -4.0, 0.0, [1.0, 6.0, 9.0], "#a8202a", ""]],
	"royal": [["cape", CHEST, 0.9, -5.0, 0.0, [13.0, 36.0, 0.0], "#8a1a3a", ""], ["sphere", CHEST, 0.95, 0.0, 0.0, [5.4, 1.8, 5.8], "#f4f0e0", ""]],
	"jersey": [["sphere", HEAD, 0.75, 0.0, 0.0, [5.2, 1.0, 5.2], "#f4f4f4", ""]],
	"wetsuit": [["box", CHEST, 0.15, -6.0, 0.0, [3.0, 10.0, 5.0], "#ffd23a", ""]],
	"shadow": [["cape", CHEST, 0.9, -5.0, 0.0, [12.0, 32.0, 0.0], "#0a0a12", ""], ["sphere", HEAD, 0.65, 3.6, 1.4, [0.8, 0.6, 1.0], "#ff3a3a", "mirror glow"]],
	"explorer": [["box", CHEST, 0.2, -5.8, 0.0, [3.2, 8.0, 7.0], "#6a5a3a", ""], ["sphere", HEAD, 0.85, 0.0, 0.0, [6.2, 1.4, 6.2], "#c8b07a", ""]],
	"cyber": [["box", UPPER, 0.1, 0.0, 0.0, [4.0, 3.0, 4.0], "#20222e", "metal"], ["box", CHEST, 0.2, -5.2, 0.0, [1.6, 8.0, 4.0], "#3affff", "glow"]],
	"sunrise": [["cape", CHEST, 0.9, -5.0, 0.0, [11.0, 30.0, 0.0], "#ff9a5a", ""]],
	"shepherd": [["cape", CHEST, 0.92, -4.8, 0.0, [11.0, 26.0, 0.0], "#8a6238", ""], ["cone", HIPS, 1.0, 0.0, 0.0, [7.0, 19.0, 7.0], "#c8a878", "down"]],
	"patchwork": [["box", BELLY, 0.4, 4.0, 1.6, [0.8, 3.0, 2.8], "#e8a83a", ""], ["box", CHEST, 0.3, 4.2, -1.6, [0.8, 2.8, 2.6], "#5aa05a", ""]],
	"moonwalker": [["box", CHEST, 0.2, -6.0, 0.0, [3.6, 9.0, 7.0], "#5a64a8", ""], ["sphere", CHEST, 0.9, 0.0, 0.0, [4.4, 1.6, 4.4], "#ffd23a", "metal"]],
	"prism": [["cone", UPPER, 0.1, 0.0, 2.6, [1.2, 4.0, 1.2], "#8af4ff", "out glow"], ["cone", HEAD, 1.0, -0.5, 0.0, [1.0, 5.0, 1.0], "#ff8af0", "glow"]],
	"champion": [["cape", CHEST, 0.9, -5.0, 0.0, [12.0, 30.0, 0.0], "#1a2a6a", ""], ["box", BELLY, 0.4, 4.4, 0.0, [1.0, 4.0, 5.0], "#ffd23a", "metal"]],
	"gilded": [["sphere", HEAD, 1.05, 0.0, 1.8, [0.9, 3.4, 2.0], "#7ac84a", "mirror"]],
	"traveller": [["box", CHEST, 0.2, -5.8, 0.0, [3.4, 9.0, 8.0], "#a8442a", ""], ["sphere", CHEST, 0.62, -6.0, 0.0, [2.2, 2.2, 5.6], "#e8c878", ""],
		["cape", CHEST, 0.95, -4.6, 2.4, [3.0, 12.0, 0.0], "#a8442a", ""]],
	"heartsuit": [["sphere", CHEST, 0.5, 4.2, 0.9, [0.8, 1.6, 1.4], "#d8324a", "mirror"], ["cone", CHEST, 0.32, 4.2, 0.0, [0.8, 2.6, 1.8], "#d8324a", "down"]],
	"golden": [["sphere", UPPER, 0.08, 0.0, 0.0, [3.0, 2.6, 3.0], "#f2b632", "metal"]],
	"chrome": [["sphere", UPPER, 0.08, 0.0, 0.0, [3.0, 2.6, 3.0], "#c8ccd8", "metal"]],
	"frost": [["cone", UPPER, 0.1, 0.0, 2.6, [1.2, 4.0, 1.2], "#e8f8ff", "out metal"], ["cone", HEAD, 1.0, 0.0, 1.8, [0.8, 4.0, 0.8], "#e8f8ff", "mirror metal"]],
	"magma": [["cone", UPPER, 0.1, 0.0, 2.6, [1.2, 3.4, 1.2], "#ff6a1a", "out glow"], ["cone", HEAD, 1.0, 0.0, 1.8, [0.8, 3.4, 0.8], "#ff6a1a", "mirror glow"]],
	"keeper": [["box", CHEST, 0.2, -5.8, 0.0, [3.2, 8.0, 7.0], "#a88a58", ""], ["box", BELLY, 0.4, 0.0, 4.4, [3.0, 3.4, 1.8], "#6a4426", ""]],  # (a pack, and a pouch of treats)
	"goldheart": [["cape", CHEST, 0.9, -5.0, 0.0, [11.0, 28.0, 0.0], "#7a2a3a", ""], ["sphere", CHEST, 0.5, 4.2, 0.9, [0.8, 1.6, 1.4], "#ffd23a", "mirror metal"],
		["cone", CHEST, 0.32, 4.2, 0.0, [0.8, 2.6, 1.8], "#ffd23a", "down metal"]],
	"rainbowpal": [["cape", CHEST, 0.9, -5.0, 0.0, [11.0, 28.0, 0.0], "#c88aff", ""], ["sphere", UPPER, 0.08, 0.0, 0.0, [3.0, 2.6, 3.0], "#fff06a", ""]],
	"mermaid": [["sphere", UPPER, 0.08, 0.0, 0.0, [3.0, 2.4, 3.0], "#ffb0d8", ""], ["cone", SHIN, 0.7, 0.0, 1.6, [1.6, 4.4, 2.6], "#3ad8c0", "out"],
		["sphere", BELLY, 0.9, 3.4, 0.0, [1.2, 2.0, 2.0], "#fff0c8", "metal"]],
	"samurai": [["box", UPPER, 0.1, 0.0, 0.8, [5.0, 3.4, 2.2], "#a8202a", ""], ["box", HIPS, 0.6, 3.2, 0.0, [1.2, 6.0, 4.6], "#a8202a", ""],
		["box", HIPS, 0.4, 0.0, 4.4, [1.2, 1.2, 12.0], "#2a2030", "metal"]],
	"viking": [["cape", CHEST, 0.9, -5.0, 0.0, [10.0, 24.0, 0.0], "#7a5a3a", ""], ["sphere", CHEST, 0.95, 0.0, 0.0, [5.4, 2.4, 5.4], "#c8a878", ""],
		["box", BELLY, 0.45, 4.2, 0.0, [0.9, 2.8, 2.8], "#d8b84a", "metal"]],
	"gardener": [["box", CHEST, 0.1, 3.6, 0.0, [0.9, 5.0, 5.0], "#3a7ab8", ""], ["sphere", CHEST, 0.6, 4.0, 1.6, [1.2, 1.8, 1.8], "#ffd23a", ""]],
	"candycane": [["sphere", CHEST, 0.95, 0.0, 0.0, [5.0, 2.0, 5.0], "#ffffff", ""], ["sphere", BELLY, 0.5, 4.0, 0.0, [1.1, 1.8, 1.8], "#3ab85a", ""]],
	"phoenix": [["cape", CHEST, 0.9, -5.0, 0.0, [12.0, 28.0, 0.0], "#ff8a1a", ""], ["cone", FORE, 0.5, -1.5, 0.8, [1.4, 5.0, 3.0], "#ffd23a", "out mirror"],
		["cone", HEAD, 1.0, -0.5, 0.0, [1.4, 5.0, 1.4], "#ff4a1a", "back"]],
	"angler": [["box", CHEST, 0.2, 3.8, 1.8, [1.0, 2.6, 2.4], "#c8b078", ""], ["box", CHEST, 0.2, 3.8, -1.8, [1.0, 2.6, 2.4], "#c8b078", ""],
		["box", CHEST, 0.3, -5.6, 0.0, [3.0, 7.0, 6.4], "#8a6a3a", ""]],
	"monarch": [["cape", CHEST, 0.9, -5.0, 0.0, [15.0, 24.0, 0.0], "#ff8a1a", ""], ["cone", HEAD, 1.0, 0.6, 1.4, [0.5, 5.0, 0.5], "#1a1620", "mirror"]],
	"psalmist": [["cape", CHEST, 0.9, -5.0, 0.0, [10.0, 26.0, 0.0], "#3a5ab8", ""], ["box", HIPS, 0.5, 3.4, 0.0, [0.9, 7.0, 3.0], "#ffd23a", ""]],
	"beekeeper": [["sphere", HEAD, 0.55, 0.0, 0.0, [6.8, 1.0, 6.8], "#f4ecd0", ""], ["box", HIPS, 0.5, 0.0, 4.0, [2.8, 3.4, 1.6], "#c8842a", ""]],
}

const LIST := [
	["ninja", "Ninja Garb", 300, [["all", "#24242e"], ["head", "#24242e", "belt", "look", "0.22"],
		["belly", "#24242e", "belt", "#c8323c", "0.45"]]],
	["astronaut", "Space Suit", 450, [["all", "#eceef4"], ["head", "#eceef4", "front", "#ffcf3a", "metal 0.42"],
		["chest", "#eceef4", "front", "#d8323c", "0.2"], ["boots", "#8a8f9a"], ["gloves", "#8a8f9a"],
		["fore", "#eceef4", "cuff", "#3a6ad8", "0.25"], ["shin", "#eceef4", "cuff", "#3a6ad8", "0.25"]]],
	["knight", "Knight Armor", 500, [["all", "#b8bec8", "solid", "look", "metal"],
		["head", "#b8bec8", "belt", "#16161c", "metal 0.14"], ["belly", "#b8bec8", "belt", "#7a5230", "metal 0.4"]]],
	["pirate", "Pirate Captain", 350, [["top", "#a8202a"], ["chest", "#a8202a", "front", "#f4eedc", "0.4"],
		["pants", "#2a2a3a"], ["tall_boots", "#3a2618"], ["belly", "#a8202a", "belt", "#c8943a", "0.35"]]],
	["superhero", "Super Suit", 400, [["suit", "#2a56d8"], ["chest", "#2a56d8", "front", "#ffd23a", "0.18"],
		["hips", "#d8323c"], ["tall_boots", "#d8323c"], ["gloves", "#d8323c"], ["belly", "#2a56d8", "belt", "#ffd23a", "0.3"]]],
	["skeleton", "Skeleton", 300, [["all", "#16161c"], ["torso", "#16161c", "stripes", "#f2f0e2", "4"],
		["legs", "#16161c", "stripes", "#f2f0e2", "2"], ["arms", "#16161c", "stripes", "#f2f0e2", "2"],
		["head", "#f2f0e2"], ["hand", "#f2f0e2"], ["foot", "#f2f0e2"]]],
	["zebra", "Zebra Onesie", 250, [["all", "#f6f6f6", "stripes", "#16161c", "6"], ["hand", "#16161c"], ["foot", "#16161c"]]],
	["tiger", "Tiger Suit", 300, [["all", "#ff9a2a", "stripes", "#1c1410", "5"],
		["torso", "#ff9a2a", "front", "#f8f0e2", "0.35"], ["head", "#ff9a2a", "stripes", "#1c1410", "3"]]],
	["bee", "Bumblebee", 250, [["torso", "#ffd23a", "stripes", "#2a2218", "4"], ["hips", "#2a2218"],
		["legs", "#2a2218"], ["arms", "#2a2218"], ["neck", "#2a2218"], ["gloves", "#2a2218"], ["boots", "#2a2218"]]],
	["ladybug", "Ladybug", 250, [["torso", "#d8323c", "dots", "#16161c", "4"], ["hips", "#16161c"], ["legs", "#16161c"],
		["arms", "#16161c"], ["helmet", "#16161c"], ["gloves", "#16161c"], ["boots", "#16161c"]]],
	["cow", "Cow Suit", 220, [["all", "#f6f6f6", "dots", "#2a2a2a", "3"], ["boots", "#3a3a3a"], ["gloves", "#ff9ab0"]]],
	["chef", "Chef Whites", 200, [["top", "#f8f8f8"], ["chest", "#f8f8f8", "front", "#d8d8e0", "0.15"],
		["pants", "#2a2a2e", "check", "#e8e8e8", "6"], ["boots", "#16161c"], ["neck", "#d8323c"]]],
	["doctor", "Scrubs", 180, [["top", "#4ab8a8"], ["pants", "#4ab8a8"], ["boots", "#f4f4f4"], ["gloves", "#9ad8ff"]]],
	["firefighter", "Fire Gear", 350, [["suit", "#c8a838"], ["fore", "#c8a838", "cuff", "#e8ff4a", "glow 0.3"],
		["shin", "#c8a838", "cuff", "#e8ff4a", "glow 0.3"], ["belly", "#c8a838", "belt", "#e8ff4a", "glow 0.25"],
		["boots", "#1c1c1c"], ["gloves", "#2a2a2a"], ["head", "#d8323c"]]],
	["police", "Police Uniform", 250, [["top", "#2a3a8a"], ["chest", "#2a3a8a", "front", "#ffd23a", "metal 0.12"],
		["pants", "#14183a"], ["boots", "#101010"], ["belly", "#2a3a8a", "belt", "#101010", "0.35"]]],
	["robot", "Robo Suit", 450, [["all", "#9aa2b0", "solid", "look", "metal"], ["chest", "#9aa2b0", "front", "#4ad8ff", "glow 0.25"],
		["head", "#9aa2b0", "belt", "#4ad8ff", "glow 0.2"], ["thigh", "#9aa2b0", "base", "#3a3f4a", "metal 0.3"],
		["upper", "#9aa2b0", "base", "#3a3f4a", "metal 0.3"]]],
	["diver", "Deep Sea Diver", 400, [["suit", "#7a6a4a"], ["helmet", "#c8843a", "front", "#2a4a5a", "metal 0.4"],
		["boots", "#3a3a3a", "solid", "look", "metal"], ["gloves", "#3a3a3a"], ["belly", "#7a6a4a", "belt", "#c8843a", "metal 0.3"]]],
	["mummy", "Mummy Wraps", 280, [["all", "#e8dcb8", "stripes", "#c4b282", "8"], ["head", "#e8dcb8", "belt", "#2a2018", "0.12"]]],
	["ghost", "Sheet Ghost", 200, [["all", "#f4f6ff"], ["head", "#f4f6ff", "dots", "#1a1a2a", "2"]]],
	["snowsuit", "Snow Suit", 220, [["top", "#3a8ad8"], ["pants", "#f4f6ff"], ["gloves", "#d8323c"], ["boots", "#8a5a3a"],
		["neck", "#d8323c", "stripes", "#f4f4f4", "3"]]],
	["cowpoke", "Cowpoke", 250, [["shirt", "#c8323c", "check", "#f4e8d8", "5"], ["fore", "#c8323c", "check", "#f4e8d8", "5"],
		["pants", "#3a5a8a"], ["tall_boots", "#8a5a2a"], ["belly", "#c8323c", "belt", "#5a3a1a", "0.35"]]],
	["lumberjack", "Lumberjack", 220, [["top", "#c8323c", "check", "#1c1c1c", "4"], ["pants", "#3a5a8a"],
		["boots", "#6a4a2a"], ["gloves", "#c8a070"]]],
	["sailor", "Sailor Suit", 220, [["top", "#f4f6fa", "stripes", "#2a3a8a", "5"], ["pants", "#2a3a8a"],
		["neck", "#2a3a8a"], ["boots", "#16161c"]]],
	["tuxedo", "Tuxedo", 400, [["top", "#1a1a22"], ["chest", "#1a1a22", "front", "#f8f8f8", "0.35"], ["pants", "#1a1a22"],
		["boots", "#0a0a0a", "solid", "look", "metal"], ["neck", "#d8323c"], ["gloves", "#f8f8f8"]]],
	["clown", "Clown Suit", 250, [["torso", "#d8323c", "dots", "#ffd23a", "4"], ["arms", "#ffd23a"],
		["pants", "#3a8ad8", "dots", "#f4f4f4", "4"], ["boots", "#d8323c"], ["gloves", "#f8f8f8"], ["neck", "#ff9ac8"]]],
	["rainbow", "Rainbow Suit", 450, [["chest", "#ff4a4a", "fade", "#ff9a2a"], ["belly", "#ff9a2a", "fade", "#ffd23a"],
		["hips", "#ffd23a", "fade", "#4ad84a"], ["legs", "#4ad84a", "fade", "#3a8ad8"], ["boots", "#9a4ad8"],
		["arms", "#ff4a4a", "fade", "#9a4ad8"], ["gloves", "#9a4ad8"], ["neck", "#ff4a4a"]]],
	["galaxy", "Galaxy Suit", 500, [["all", "#1a1440", "dots", "#f4f0ff", "glow 7"], ["head", "#2a1a5a", "dots", "#ffd8ff", "glow 4"]]],
	["magma", "Magma Suit", 450, [["all", "#2a1a1a", "zigzag", "#ff6a1a", "glow 4"]]],
	["frost", "Frost Armor", 400, [["all", "#9ae0ff", "stripes", "#e8f8ff", "metal 3"]]],
	["golden", "Golden Suit", 500, [["all", "#f2b632", "solid", "look", "metal"]]],
	["chrome", "Chrome Suit", 450, [["all", "#c8ccd8", "solid", "look", "metal"]]],
	["neon", "Neon Runner", 400, [["all", "#14141e"], ["legs", "#14141e", "stripes", "#4affd8", "glow 3"],
		["arms", "#14141e", "stripes", "#ff4ad8", "glow 3"], ["chest", "#14141e", "front", "#4affd8", "glow 0.2"],
		["head", "#14141e", "belt", "#ff4ad8", "glow 0.15"]]],
	["camo", "Camo Gear", 220, [["all", "#4a5a2a", "dots", "#2a3418", "3"], ["boots", "#2a2418"], ["gloves", "#2a3418"]]],
	["karate", "Karate Gi", 200, [["top", "#f8f8f8"], ["pants", "#f8f8f8"], ["belly", "#f8f8f8", "belt", "#16161c", "0.4"]]],
	["luchador", "Luchador", 300, [["head", "#d8323c", "zigzag", "#ffd23a", "3"], ["hips", "#d8323c"],
		["tall_boots", "#d8323c", "stripes", "#ffd23a", "3"], ["gloves", "#ffd23a"]]],
	["frog", "Frog Suit", 220, [["all", "#5ac84a"], ["torso", "#5ac84a", "front", "#e8f4a8", "0.4"], ["hand", "#3a9a2a"],
		["foot", "#3a9a2a"]]],
	["dino", "Dino Onesie", 280, [["all", "#5ac84a"], ["torso", "#5ac84a", "back", "#ffb02a", "0.3"],
		["helmet", "#5ac84a", "back", "#ffb02a", "0.3"], ["belly", "#5ac84a", "front", "#e8f4a8", "0.4"]]],
	["penguin", "Penguin Suit", 250, [["all", "#1a1a2a"], ["torso", "#1a1a2a", "front", "#f8f8f8", "0.45"],
		["foot", "#ffb02a"], ["head", "#1a1a2a", "front", "#f8f8f8", "0.2"]]],
	["bunny", "Bunny Onesie", 220, [["all", "#f4f0f4"], ["belly", "#f4f0f4", "front", "#ffb0c8", "0.4"]]],
	["fox", "Fox Onesie", 250, [["all", "#ff8a2a"], ["torso", "#ff8a2a", "front", "#f8f0e8", "0.4"], ["hand", "#2a2a2a"],
		["foot", "#2a2a2a"], ["fore", "#ff8a2a", "cuff", "#2a2a2a", "0.4"]]],
	["wizard", "Wizard Robe", 350, [["top", "#5a3a8a", "dots", "#ffd23a", "glow 6"], ["pants", "#5a3a8a"],
		["boots", "#3a2a1a"], ["belly", "#5a3a8a", "belt", "#ffd23a", "0.3"]]],
	["vampire", "Vampire Cloak", 350, [["top", "#1a1a22", "back", "#a8202a", "0.35"], ["neck", "#a8202a"],
		["pants", "#1a1a22"], ["boots", "#0a0a0a"], ["chest", "#1a1a22", "front", "#f4f4f4", "0.25"]]],
	["pajamas", "Pajamas", 180, [["top", "#8ac8ff", "stripes", "#f4f8ff", "4"], ["pants", "#8ac8ff", "stripes", "#f4f8ff", "4"],
		["foot", "#ff9ac8"]]],
	["jersey", "Hoops Jersey", 220, [["torso", "#ff7a1a"], ["shorts", "#ff7a1a", "cuff", "#f4f4f4", "0.2"],
		["shin", "#f4f4f4", "base", "#ff7a1a", "0.2"], ["boots", "#f4f4f4"]]],
	["soccer", "Soccer Kit", 220, [["shirt", "#2a8a3a", "stripes", "#f4f4f4", "4"], ["shorts", "#f4f4f4"],
		["shin", "#2a8a3a"], ["boots", "#1a1a1a"]]],
	["wetsuit", "Wetsuit", 250, [["all", "#1a1a2a"], ["arms", "#1a1a2a", "cuff", "#ffd23a", "0.25"],
		["legs", "#1a1a2a", "cuff", "#ffd23a", "0.2"], ["head", "#1a1a2a", "front", "#6ad8ff", "metal 0.35"],
		["foot", "#1a1a2a", "cuff", "#3a8ad8", "0.6"]]],
	["royal", "Royal Robes", 450, [["top", "#8a1a3a"], ["neck", "#f4f0e0", "dots", "#1a1a1a", "5"],
		["chest", "#8a1a3a", "front", "#ffd23a", "metal 0.12"], ["pants", "#f4f4f4"], ["gloves", "#f4f4f4"],
		["boots", "#ffd23a", "solid", "look", "metal"]]],
	["shadow", "Shadow Form", 500, [["all", "#0a0a12"], ["head", "#0a0a12", "belt", "#ff3a3a", "glow 0.12"]]],
	["explorer", "Explorer", 220, [["top", "#c8b07a"], ["pants", "#8a7a4a"], ["tall_boots", "#5a3a1a"],
		["belly", "#c8b07a", "belt", "#5a3a1a", "0.35"], ["chest", "#c8b07a", "front", "#a8905a", "0.2"]]],
	["cyber", "Cyber Suit", 450, [["all", "#20222e", "zigzag", "#3affff", "glow 3"], ["head", "#20222e", "belt", "#3affff", "glow 0.15"]]],
	# (only earned: the goals', the kindness', Remix mode's and Party Night's achievements)
	["confetti", "Confetti Suit", 300, [["all", "#fff6e8", "dots", "#ff5a8a", "5"], ["arms", "#fff6e8", "dots", "#3ab8ff", "5"],
		["pants", "#fff6e8", "dots", "#ffb02a", "5"], ["gloves", "#ff5a8a"], ["boots", "#3ab8ff"], ["belly", "#fff6e8", "belt", "#8a5aff", "0.3"]]],
	["sunrise", "Sunrise Robe", 450, [["chest", "#ffe08a", "fade", "#ffb05a"], ["belly", "#ffb05a", "fade", "#ff7a6a"], ["hips", "#ff7a6a"],
		["legs", "#ff7a6a", "fade", "#7a4a9a"], ["arms", "#ffe08a", "fade", "#ff7a6a"], ["neck", "#fff4c8", "solid", "look", "glow"],
		["boots", "#4a2a6a"], ["gloves", "#fff4c8"]]],
	["crew", "Crew Jacket", 300, [["top", "#2a4a9a"], ["chest", "#2a4a9a", "front", "look", "0.4"], ["arms", "#f4f0e2", "cuff", "#2a4a9a", "0.2"],
		["pants", "#3a3a4a"], ["boots", "#f4f0e2", "base", "look", "0.3"], ["neck", "look"]]],
	["patchwork", "Patchwork Suit", 400, [["chest", "#d8604a", "check", "#f4d8a0", "3"], ["belly", "#4a8ab8", "check", "#e8f0f4", "3"],
		["hips", "#5aa05a"], ["thigh", "#5aa05a", "check", "#e8f4c8", "3"], ["shin", "#b87ab8", "check", "#f8e8f8", "3"],
		["upper", "#e8a83a", "check", "#fff4d8", "3"], ["fore", "#5a7ab8", "dots", "#f4f4f4", "4"], ["boots", "#7a4a2a"], ["neck", "#d8604a"]]],
	["heartsuit", "Kind Heart Sweater", 300, [["top", "#ff8aa8"], ["chest", "#ff8aa8", "front", "#fff4f6", "0.3"], ["fore", "#ff8aa8", "cuff", "#fff4f6", "0.3"],
		["neck", "#fff4f6", "stripes", "#ff8aa8", "3"], ["pants", "#6a4a6a"], ["boots", "#fff4f6", "base", "#ff8aa8", "0.4"]]],
	["shepherd", "Shepherd's Robe", 450, [["top", "#c8a878", "stripes", "#8a6238", "3"], ["pants", "#c8a878"], ["belly", "#c8a878", "belt", "#6a4426", "0.4"],
		["fore", "#c8a878", "cuff", "#f4ead4", "0.35"], ["neck", "#f4ead4"], ["boots", "#6a4426", "stripes", "#c89a68", "3"]]],
	["moonwalker", "Moonwalker", 400, [["all", "#d8dcec", "dots", "#a8aec8", "3"], ["head", "#d8dcec", "front", "#3a4a9a", "metal 0.45"],
		["gloves", "#5a64a8"], ["boots", "#5a64a8", "cuff", "#ffd23a", "0.3"], ["belly", "#d8dcec", "belt", "#ffd23a", "metal 0.25"]]],
	["prism", "Prism Suit", 500, [["chest", "#8af4ff", "zigzag", "#ff8af0", "glow 3"], ["belly", "#ff8af0", "zigzag", "#fff08a", "glow 3"],
		["hips", "#fff08a"], ["legs", "#a88aff", "zigzag", "#8af4ff", "glow 3"], ["arms", "#a88aff", "zigzag", "#ff8af0", "glow 3"],
		["neck", "#ffffff"], ["gloves", "#ffffff"], ["boots", "#ffffff"]]],
	["disco", "Disco Suit", 400, [["top", "#c83ae0", "check", "#f4d8ff", "metal 6"], ["pants", "#c83ae0"], ["shin", "#c83ae0", "cuff", "#ffd23a", "glow 0.4"],
		["fore", "#c83ae0", "cuff", "#ffd23a", "glow 0.4"], ["chest", "#c83ae0", "front", "#ffd23a", "metal 0.2"], ["boots", "#f4f4f8", "solid", "look", "metal"]]],
	["champion", "Champion's Robe", 500, [["top", "#1a2a6a"], ["chest", "#1a2a6a", "front", "#ffd23a", "metal 0.3"], ["belly", "#1a2a6a", "belt", "#ffd23a", "metal 0.6"],
		["shorts", "#ffd23a", "solid", "look", "metal"], ["gloves", "#d8323c"], ["tall_boots", "#f4f4f8", "cuff", "#d8323c", "0.2"], ["neck", "#ffd23a"]]],
	["gilded", "Gilded Sprout", 450, [["all", "#ffcf4a", "stripes", "#fff0a8", "metal 4"], ["belly", "#ffcf4a", "front", "#7ac84a", "0.4"], ["hand", "#7ac84a"],
		["foot", "#7ac84a"], ["head", "#ffcf4a", "belt", "#7ac84a", "0.12"]]],
	["traveller", "Far Traveller", 400, [["top", "#3a7a7a"], ["chest", "#3a7a7a", "front", "#e8c878", "0.3"], ["fore", "#e8c878", "stripes", "#3a7a7a", "3"],
		["belly", "#3a7a7a", "belt", "#a8442a", "0.5"], ["pants", "#7a5a3a", "zigzag", "#a8844a", "4"], ["tall_boots", "#4a2e1a"], ["neck", "#a8442a", "stripes", "#e8c878", "3"]]],
	# (growing pets up: PetGrowth)
	["keeper", "Pet Keeper", 300, [["top", "#6a8a4a"], ["chest", "#6a8a4a", "front", "#e8dcb8", "0.35"], ["fore", "#6a8a4a", "cuff", "#e8dcb8", "0.25"],
		["belly", "#6a8a4a", "belt", "#6a4426", "0.4"], ["shorts", "#a88a58"], ["shin", "#e8dcb8", "stripes", "#6a8a4a", "4"], ["boots", "#5a3a1a"], ["neck", "look"]]],
	["goldheart", "Heart of Gold", 450, [["top", "#7a2a3a"], ["chest", "#7a2a3a", "front", "#ffd23a", "metal 0.35"], ["fore", "#7a2a3a", "cuff", "#ffd23a", "metal 0.35"],
		["belly", "#7a2a3a", "belt", "#ffd23a", "metal 0.4"], ["pants", "#4a1a2a", "stripes", "#ffd23a", "metal 6"], ["boots", "#ffd23a", "solid", "look", "metal"], ["neck", "#fff0c0"]]],
	["rainbowpal", "Rainbow Friend", 500, [["chest", "#ff6a7a", "fade", "#ffb04a"], ["belly", "#ffb04a", "fade", "#fff06a"], ["hips", "#fff06a", "fade", "#6ae88a"],
		["thigh", "#6ae88a", "fade", "#6ab8ff"], ["shin", "#6ab8ff", "fade", "#c88aff"], ["upper", "#ff6a7a", "fade", "#fff06a"], ["fore", "#6ae88a", "fade", "#6ab8ff"],
		["neck", "#ffffff"], ["gloves", "#ffffff"], ["boots", "#ffffff", "base", "#c88aff", "0.4"]]],
	# (ten more for the shop and the crystal chests)
	["mermaid", "Merfolk", 400, [["chest", "#ffb0d8", "fade", "#b08aff"], ["belly", "#2ab8b0", "belt", "#fff0c8", "0.25"], ["hips", "#2ab8b0", "dots", "#8affe0", "3"],
		["legs", "#1a9a9a", "dots", "#6af0d8", "3"], ["foot", "#3ad8c0"], ["fore", "#2ab8b0", "cuff", "#ffb0d8", "0.3"]]],
	["samurai", "Samurai Armor", 450, [["top", "#2a2a3a"], ["chest", "#a8202a", "stripes", "#2a2030", "3"], ["belly", "#a8202a", "belt", "#d8b84a", "0.4"],
		["shorts", "#a8202a", "stripes", "#2a2030", "4"], ["shin", "#2a2a3a", "base", "#d8b84a", "0.3"], ["fore", "#2a2a3a", "cuff", "#d8b84a", "metal 0.3"], ["boots", "#3a2a20"]]],
	["viking", "Viking Furs", 350, [["top", "#8a6a4a"], ["chest", "#6a7a8a", "check", "#8a9aaa", "metal 3"], ["belly", "#5a3a20", "belt", "#d8b84a", "metal 0.4"],
		["fore", "#8a6a4a", "cuff", "#c8a878", "0.4"], ["pants", "#4a5a4a"], ["tall_boots", "#5a3a20", "base", "#c8a878", "0.35"]]],
	["gardener", "Gardener", 220, [["shirt", "#ffe08a", "check", "#f0a04a", "4"], ["belly", "#3a7ab8", "belt", "#6a4426", "0.25"], ["pants", "#3a7ab8"],
		["shin", "#3a7ab8", "cuff", "#8ac0e8", "0.2"], ["gloves", "#5ab84a"], ["boots", "#5ab84a", "cuff", "#2a7a3a", "0.3"]]],
	["candycane", "Candy Cane", 300, [["suit", "#ffffff", "stripes", "#e8303a", "4"], ["belly", "#ffffff", "belt", "#3ab85a", "0.4"], ["neck", "#3ab85a"],
		["gloves", "#3ab85a"], ["boots", "#3ab85a", "cuff", "#ffffff", "0.35"]]],
	["phoenix", "Phoenix Plumage", 500, [["chest", "#ffd23a", "fade", "#ff8a1a", "glow"], ["belly", "#ff8a1a", "fade", "#ff4a1a", "glow"], ["hips", "#e8301a"],
		["legs", "#a81a2a", "zigzag", "#ff8a1a", "glow 4"], ["arms", "#ff8a1a", "zigzag", "#ffd23a", "glow 3"], ["neck", "#ffd23a"], ["gloves", "#ffe86a"], ["boots", "#ffd23a"]]],
	["angler", "Gone Fishing", 250, [["shirt", "#e8d8b0", "check", "#c85a4a", "4"], ["chest", "#8a9a5a"], ["belly", "#8a9a5a", "belt", "#5a3a20", "0.3"],
		["fore", "look"], ["pants", "#4a6a5a"], ["tall_boots", "#3a5a3a", "cuff", "#c8b078", "0.2"]]],
	["monarch", "Monarch Butterfly", 450, [["all", "#1a1620"], ["chest", "#ff8a1a", "zigzag", "#1a1620", "3"], ["belly", "#1a1620", "dots", "#ffffff", "3"],
		["arms", "#ff8a1a", "stripes", "#1a1620", "4"], ["shin", "#1a1620", "dots", "#ffffff", "3"], ["boots", "#ff8a1a"], ["head", "#1a1620", "front", "look", "0.4"]]],
	["psalmist", "Psalm Singer", 450, [["top", "#f4ecd8"], ["chest", "#f4ecd8", "front", "#3a5ab8", "0.35"], ["belly", "#f4ecd8", "belt", "#ffd23a", "0.5"],
		["fore", "#f4ecd8", "cuff", "#3a5ab8", "0.3"], ["hips", "#3a5ab8"], ["legs", "#f4ecd8", "stripes", "#3a5ab8", "6"], ["boots", "#8a5a2a"]]],
	["beekeeper", "Beekeeper", 280, [["suit", "#f8f4e4"], ["belly", "#f8f4e4", "belt", "#c8842a", "0.35"], ["fore", "#f8f4e4", "cuff", "#ffd23a", "0.3"],
		["shin", "#f8f4e4", "cuff", "#ffd23a", "0.2"], ["chest", "#f8f4e4", "front", "#ffd23a", "0.2"], ["gloves", "#ffd23a"], ["boots", "#2a2030", "stripes", "#ffd23a", "3"]]],
]


static func count() -> int:
	return LIST.size()


static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i][0] == id:
			return i
	return -1


static func name_of(id: String) -> String:
	var i := index_of(id)
	return str(LIST[i][1]) if i >= 0 else "No costume"


static func price_of(id: String) -> int:
	var i := index_of(id)
	return int(LIST[i][2]) if i >= 0 else PRICE


static func ids() -> Array[String]:
	var out: Array[String] = []
	for c in LIST:
		out.append(str(c[0]))
	return out


static var _cache: Dictionary = {}


## The shader's per-part arrays for costume `id`: [colours, second colours, pattern
## info (pattern, metal, glow, scale)]; a colour's alpha 0 means "the look". With
## `shaped` (the live 3D figures), patterns gear() builds as shapes aren't painted.
static func uniforms(id: String, shaped := false) -> Array:
	var key := id + ("|3d" if shaped else "")
	if _cache.has(key):
		return _cache[key]
	var col := PackedColorArray()
	var alt := PackedColorArray()
	var pat := PackedVector4Array()
	col.resize(PARTS)
	alt.resize(PARTS)
	pat.resize(PARTS)
	for p in PARTS:
		col[p] = Color(0, 0, 0, 0)
		alt[p] = Color(0, 0, 0, 0)
		pat[p] = Vector4.ZERO
	var i := index_of(id)
	if i >= 0:
		for e: Array in LIST[i][3]:
			var c := _colour(str(e[1]))
			var a := _colour(str(e[3]) if e.size() > 3 else "look")
			var pattern: int = PATTERNS.get(str(e[2]) if e.size() > 2 else "solid", 0)
			var metal := 0.0
			var glow := 0.0
			var scale := 0.0
			for flag in (str(e[4]) if e.size() > 4 else "").split(" ", false):
				if flag == "metal":
					metal = 1.0
				elif flag == "glow":
					glow = 1.0
				elif flag.is_valid_float():
					scale = flag.to_float()
			for part: int in GROUPS[str(e[0])]:
				col[part] = c
				alt[part] = a
				pat[part] = Vector4(0.0 if shaped and SHAPED.has(pattern) and a.a > 0.5 else pattern, metal, glow, scale)
	_cache[key] = [col, alt, pat]
	return _cache[key]


## What a costume adds to a 3D figure, as pieces for RigModel: {kind, part, t, t1,
## forward, side, size: Vector3, extra, colour, metal, glow, mirror, aim}. From its
## entries: a cuff, base or belt is a raised band, a front panel a chest plate or a
## visor, a back panel a cape, metal a fitted shell with lips; then EXTRAS.
static func gear(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var i := index_of(id)
	if i < 0:
		return out
	var built := {}  # part -> its last piece per kind, so later entries replace earlier ones
	for e: Array in LIST[i][3]:
		var pattern := str(e[2]) if e.size() > 2 else "solid"
		var second := _colour(str(e[3]) if e.size() > 3 else "look")
		var flags := (str(e[4]) if e.size() > 4 else "").split(" ", false)
		var metal := flags.has("metal")
		var glow := flags.has("glow")
		var k := 0.0
		for f in flags:
			if f.is_valid_float():
				k = f.to_float()
		for part: int in GROUPS[str(e[0])]:
			if metal and pattern == "solid" and part != HAND:
				built["%d:shell" % part] = {kind = "band", part = part, t = 0.0, t1 = 1.0, extra = 0.28, colour = _colour(str(e[1])), metal = true, glow = false}
				built["%d:lip" % part] = {kind = "band", part = part, t = 0.9, t1 = 1.0, extra = 0.6, colour = _colour(str(e[1])), metal = true, glow = false}
			if second.a < 0.5:
				continue
			var head := part == HEAD
			match pattern:
				"cuff":
					built["%d:cuff" % part] = {kind = "band", part = part, t = 1.0 - (k if k > 0.0 else 0.35), t1 = 1.0, extra = 0.55, colour = second, metal = metal, glow = glow}
				"base":
					built["%d:base" % part] = {kind = "band", part = part, t = 0.0, t1 = k if k > 0.0 else 0.35, extra = 0.55, colour = second, metal = metal, glow = glow}
				"belt":
					var w := (k if k > 0.0 else 0.25) * 0.5
					built["%d:belt" % part] = {kind = "band", part = part, t = 0.5 - w, t1 = 0.5 + w, extra = 0.35 if head else 0.8, colour = second, metal = metal, glow = glow}
				"front":
					if head:
						built["%d:front" % part] = {kind = "sphere", part = part, t = 0.6, forward = 2.2, side = 0.0, size = Vector3(3.0, 3.8, 4.5), colour = second, metal = metal, glow = glow, paint = true}
					elif part == CHEST or part == BELLY:
						built["%d:front" % part] = {kind = "sphere", part = part, t = 0.5, forward = 3.0, side = 0.0, size = Vector3(1.7, 2.2 + 7.0 * k, 3.1), colour = second, metal = metal, glow = glow, paint = true}
				"back":
					if part == CHEST:
						built["%d:back" % part] = {kind = "cape", part = part, t = 0.9, forward = -5.0, side = 0.0, size = Vector3(10.0, 26.0, 0.0), colour = second, metal = false, glow = false}
					elif not head:
						built["%d:back" % part] = {kind = "sphere", part = part, t = 0.5, forward = -2.6, side = 0.0, size = Vector3(2.0, 4.0, 3.2), colour = second, metal = metal, glow = glow, paint = true}
	for p: Dictionary in built.values():
		out.append(p)
	for x: Array in EXTRAS.get(id, []):
		var flags := str(x[7]).split(" ", false)
		var aim := ""
		for f in ["back", "front", "out", "down"]:
			if flags.has(f):
				aim = f
		var s: Array = x[5]
		var along := float(x[2])
		if int(x[1]) == HEAD and along >= 0.9 and float(x[4]) != 0.0:
			along += 0.75  # (ears and antennae start up on the crown, which is well above the capsule's end)
		out.append({kind = x[0], part = x[1], t = along, forward = x[3], side = x[4], size = Vector3(s[0], s[1], s[2]), colour = Color(str(x[6])),
			metal = flags.has("metal"), glow = flags.has("glow"), mirror = flags.has("mirror"), aim = aim})
	return out


static var _icons: Dictionary = {}


## A little shirt in the costume's own colours (the crystal chest's pop-up).
static func icon(id: String) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var u := uniforms(id)
	var col: PackedColorArray = u[0]
	var top: Color = col[CHEST] if col[CHEST].a > 0.5 else (col[BELLY] if col[BELLY].a > 0.5 else Color.WHITE)
	var alt: Color = col[HIPS] if col[HIPS].a > 0.5 and col[HIPS] != top else top.darkened(0.35)
	const SHIRT: Array[String] = ["..##..##..", "####..####", "##########", "##.####.##", "...####...",
		"...####...", "...####...", "...====...", "...=..=...", "...=..=..."]
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in SHIRT.size():
		for x in SHIRT[y].length():
			var ch := SHIRT[y][x]
			if ch != ".":
				img.set_pixel(x + 1, y + 1, top if ch == "#" else alt)
	for y in 12:  # a dark outline
		for x in 12:
			if img.get_pixel(x, y).a == 0.0:
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var at := Vector2i(x, y) + o
					if at.x >= 0 and at.y >= 0 and at.x < 12 and at.y < 12 and img.get_pixelv(at).a > 0.0 \
							and img.get_pixelv(at) != Color(0.08, 0.06, 0.11):
						img.set_pixel(x, y, Color(0.08, 0.06, 0.11))
						break
	_icons[id] = ImageTexture.create_from_image(img)
	return _icons[id]


static func _colour(s: String) -> Color:
	return Color(0, 0, 0, 0) if s == "look" or s == "" else Color(s)
