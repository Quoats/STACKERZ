class_name Scripture extends RefCounted

## The word of God in the game: verses from the Holy Bible (King James Version) shown on the loading screen, under
## the title's blessing and on the islands' hilltop crosses - and mixed in on the loading screen, a nudge to go and
## enjoy real life (REMINDERS). Presentation only: nothing here touches the game.

const VERSES: Array[Array] = [
	["For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life.", "John 3:16"],
	["I am the way, the truth, and the life: no man cometh unto the Father, but by me.", "John 14:6"],
	["I can do all things through Christ which strengtheneth me.", "Philippians 4:13"],
	["Rejoice in the Lord alway: and again I say, Rejoice.", "Philippians 4:4"],
	["The LORD is my shepherd; I shall not want.", "Psalm 23:1"],
	["Thy word is a lamp unto my feet, and a light unto my path.", "Psalm 119:105"],
	["This is the day which the LORD hath made; we will rejoice and be glad in it.", "Psalm 118:24"],
	["Behold, how good and how pleasant it is for brethren to dwell together in unity!", "Psalm 133:1"],
	["God is our refuge and strength, a very present help in trouble.", "Psalm 46:1"],
	["O give thanks unto the LORD; for he is good: for his mercy endureth for ever.", "Psalm 136:1"],
	["Let every thing that hath breath praise the LORD. Praise ye the LORD.", "Psalm 150:6"],
	["Trust in the LORD with all thine heart; and lean not unto thine own understanding.", "Proverbs 3:5"],
	["Iron sharpeneth iron; so a man sharpeneth the countenance of his friend.", "Proverbs 27:17"],
	["Two are better than one; because they have a good reward for their labour.", "Ecclesiastes 4:9"],
	["Be strong and of a good courage; be not afraid, neither be thou dismayed: for the LORD thy God is with thee whithersoever thou goest.", "Joshua 1:9"],
	["In the beginning God created the heaven and the earth.", "Genesis 1:1"],
	["The LORD bless thee, and keep thee.", "Numbers 6:24"],
	["And we know that all things work together for good to them that love God.", "Romans 8:28"],
	["Jesus Christ the same yesterday, and to day, and for ever.", "Hebrews 13:8"],
	["Let your light so shine before men, that they may see your good works, and glorify your Father which is in heaven.", "Matthew 5:16"],
	["Come unto me, all ye that labour and are heavy laden, and I will give you rest.", "Matthew 11:28"],
	["He is not here: for he is risen, as he said.", "Matthew 28:6"],
	["The grace of our Lord Jesus Christ be with you all. Amen.", "Revelation 22:21"],
]

## Now and then on the loading screen instead of a verse (about one load in three).
const REMINDERS: Array[String] = [
	"Take a break and go outside - the grass is waiting to be touched.",
	"Been playing a while? Stretch, drink some water, look out of a window.",
	"Try something new today: a new food, a new walk, a new hobby.",
	"Go play outside together - real life has the best graphics.",
	"Call a friend or a grandparent today. They'd love to hear from you.",
	"Read a chapter of a good book today - or of the Good Book.",
	"Help someone at home without being asked.",
	"Get some sunshine - your eyes will thank you.",
	"Ride a bike, kick a ball, go for a walk. Your legs have a moveset too.",
	"Make something with your hands: draw, build, cook or bake.",
	"Learn one new thing today that isn't in a game.",
]

## The ones short enough for a sign on a cross.
const SHORT_MAX := 70

static var _last := -1


## A verse ([words, where]), a different one from last time.
static func any() -> Array:
	var i := randi() % VERSES.size()
	if i == _last:
		i = (i + 1) % VERSES.size()
	_last = i
	return VERSES[i]


## A short verse picked by `key` (the same one for the same key: an island's cross keeps its verse).
static func short_for(key: String) -> Array:
	var short: Array = VERSES.filter(func(v: Array) -> bool: return str(v[0]).length() <= SHORT_MAX)
	return short[posmod(hash(key), short.size())]


## The loading screen's line: mostly a verse, now and then a reminder to go and enjoy real life.
static func loading_line() -> String:
	if randi() % 3 == 0:
		return REMINDERS[randi() % REMINDERS.size()]
	return line(any())


## A verse as one line of text: "words" - Where.
static func line(v: Array) -> String:
	return "\"%s\"  - %s" % [v[0], v[1]]
