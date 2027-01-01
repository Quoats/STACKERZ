class_name Seeds

## The seeds: how many lie in each level and out on each island, and the pets each island's shop takes them for.
## A seed is found once (Session.seed_finds keeps which), so an island holds a set number of its own kind, and its
## shop's prices share that number out to the last seed: find them all and every pet there can be yours, with none
## left over. The prices are worked out from COUNTS, so they always add up, however many there are.
## tools/spread_seeds.py lays the seeds out (6-12 in a level, 20-30 out on an island) and writes COUNTS.

const MOST := 60  # seeds a place can have (each is a bit in the save)

## What each island's shop sells (Session.WORLDS' order), the cheapest first: pets that suit the place.
const PETS := [
	[61, 64, 65],   # Sunny Meadows: Capy, Flossie, Regal
	[62, 59, 66],   # Frost Peaks: Rusty, Tusk, Moby
	[73, 75],       # Spooky Hollow: Snooze, Kitsu
	[58, 74, 76],   # Dragon's Roost: Blaze, Gryff, Midas
	[63, 70],       # Wild West: Llamo, Zigzag
	[67, 72, 68],   # Pirate Cove: Octo, Polly, Chomp
	[71, 69],       # Sunscorch Desert: Trunky, Stripes
	[60, 77],       # Planet Zorb: Lotl, Prism
]
## How an island's seeds are shared out (in hundredths; the dearest takes what's left, to the last seed).
const SHARES := {1: [], 2: [40], 3: [22, 33]}

# (written by tools/spread_seeds.py: island -> its places, and how many are in each)
#COUNTS
const COUNTS := [
	{
		"isle:res://maps/world_1.json": 26,
		"res://levels/w1_1.json": 11,
		"res://levels/w1_2.json": 8,
		"res://levels/meadow_run_3d.json": 12,
		"res://levels/w1_3.json": 12,
		"res://levels/w1_4.json": 6,
		"res://levels/blob_3d.json": 8,
		"res://levels/w1_5.json": 10,
		"res://levels/chicken_3d.json": 10,
	},
	{
		"isle:res://maps/world_2.json": 30,
		"res://levels/w2_1.json": 7,
		"res://levels/w2_2.json": 10,
		"res://levels/frost_run_3d.json": 12,
		"res://levels/w2_3.json": 11,
		"res://levels/w2_4.json": 7,
		"res://levels/golem_3d.json": 10,
		"res://levels/w2_5.json": 11,
	},
	{
		"isle:res://maps/world_3.json": 29,
		"res://levels/w3_1.json": 10,
		"res://levels/w3_2.json": 10,
		"res://levels/haunt_run_3d.json": 10,
		"res://levels/w3_3.json": 6,
		"res://levels/w3_4.json": 7,
		"res://levels/phantom_3d.json": 12,
		"res://levels/w3_5.json": 10,
		"res://levels/w3_6.json": 10,
		"res://levels/w3_7.json": 7,
		"res://levels/w3_8.json": 12,
		"res://levels/skeleton_3d.json": 7,
	},
	{
		"isle:res://maps/dragon_roost.json": 21,
		"res://levels/roost_1.json": 10,
		"res://levels/roost_2.json": 8,
		"res://levels/castle_run_3d.json": 8,
		"res://levels/roost_3.json": 12,
		"res://levels/roost_4.json": 6,
		"res://levels/dragon_3d.json": 12,
	},
	{
		"isle:res://maps/wild_west.json": 29,
		"res://levels/w5_1.json": 12,
		"res://levels/w5_2.json": 11,
		"res://levels/west_run_3d.json": 6,
		"res://levels/w5_3.json": 6,
		"res://levels/w5_4.json": 8,
		"res://levels/bull_3d.json": 9,
		"res://levels/w5_5.json": 8,
	},
	{
		"isle:res://maps/pirate_cove.json": 29,
		"res://levels/w6_1.json": 9,
		"res://levels/w6_2.json": 6,
		"res://levels/pirate_run_3d.json": 10,
		"res://levels/w6_3.json": 12,
		"res://levels/w6_4.json": 6,
		"res://levels/captain_3d.json": 11,
		"res://levels/w6_5.json": 8,
	},
	{
		"isle:res://maps/sunscorch_desert.json": 22,
		"res://levels/w7_1.json": 9,
		"res://levels/w7_2.json": 12,
		"res://levels/desert_run_3d.json": 9,
		"res://levels/w7_3.json": 8,
		"res://levels/w7_4.json": 8,
		"res://levels/pharaoh_3d.json": 9,
		"res://levels/w7_5.json": 12,
	},
	{
		"isle:res://maps/planet_zorb.json": 21,
		"res://levels/w8_1.json": 7,
		"res://levels/w8_2.json": 8,
		"res://levels/alien_run_3d.json": 11,
		"res://levels/w8_3.json": 10,
		"res://levels/w8_4.json": 7,
		"res://levels/ufo_3d.json": 12,
		"res://levels/w8_5.json": 9,
	},
]
#/COUNTS


## How many of island `w`'s seeds there are to find, out on it and in its levels.
static func total(w: int) -> int:
	var n := 0
	if w >= 0 and w < COUNTS.size():
		for place: String in COUNTS[w]:
			n += int(COUNTS[w][place])
	return n


## The island a shop pet is sold on (-1: none sells it).
static func home(pet: int) -> int:
	for w in PETS.size():
		if (PETS[w] as Array).has(pet):
			return w
	return -1


## What a shop pet costs, in its island's seeds.
static func price(pet: int) -> int:
	var w := home(pet)
	if w < 0:
		return 0
	var sold: Array = PETS[w]
	var all := total(w)
	var shares: Array = SHARES[sold.size()]
	var left := all
	for i in shares.size():
		var cost := all * int(shares[i]) / 100
		if sold[i] == pet:
			return cost
		left -= cost
	return left


## How many bits are set.
static func count(bits: int) -> int:
	var n := 0
	while bits != 0:
		bits &= bits - 1
		n += 1
	return n
