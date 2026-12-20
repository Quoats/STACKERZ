class_name Scripture extends RefCounted

## The word of God in the game: verses from the Holy Bible (New Living Translation, Catholic Edition) shown on the loading screen, under
## the title's blessing and on the islands' hilltop crosses - and mixed in on the loading screen, a nudge to go and
## enjoy real life (REMINDERS). Presentation only: nothing here touches the game.

const VERSES: Array[Array] = [
	["For this is how God loved the world: He gave his one and only Son, so that everyone who believes in him will not perish but have eternal life.", "John 3:16"],
	["I am the way, the truth, and the life. No one can come to the Father except through me.", "John 14:6"],
	["For I can do everything through Christ, who gives me strength.", "Philippians 4:13"],
	["Always be full of joy in the Lord. I say it again - rejoice!", "Philippians 4:4"],
	["The LORD is my shepherd; I have all that I need.", "Psalm 23:1"],
	["Your word is a lamp to guide my feet and a light for my path.", "Psalm 119:105"],
	["This is the day the LORD has made. We will rejoice and be glad in it.", "Psalm 118:24"],
	["How wonderful and pleasant it is when brothers live together in harmony!", "Psalm 133:1"],
	["God is our refuge and strength, always ready to help in times of trouble.", "Psalm 46:1"],
	["Give thanks to the LORD, for he is good! His faithful love endures forever.", "Psalm 136:1"],
	["Let everything that breathes sing praises to the LORD! Praise the LORD!", "Psalm 150:6"],
	["Trust in the LORD with all your heart; do not depend on your own understanding.", "Proverbs 3:5"],
	["As iron sharpens iron, so a friend sharpens a friend.", "Proverbs 27:17"],
	["Two people are better off than one, for they can help each other succeed.", "Ecclesiastes 4:9"],
	["This is my command - be strong and courageous! Do not be afraid or discouraged. For the LORD your God is with you wherever you go.", "Joshua 1:9"],
	["In the beginning God created the heavens and the earth.", "Genesis 1:1"],
	["May the LORD bless you and protect you.", "Numbers 6:24"],
	["And we know that God causes everything to work together for the good of those who love God.", "Romans 8:28"],
	["Jesus Christ is the same yesterday, today, and forever.", "Hebrews 13:8"],
	["Let your good deeds shine out for all to see, so that everyone will praise your heavenly Father.", "Matthew 5:16"],
	["Come to me, all of you who are weary and carry heavy burdens, and I will give you rest.", "Matthew 11:28"],
	["He isn't here! He is risen from the dead, just as he said would happen.", "Matthew 28:6"],
	["May the grace of the Lord Jesus be with God's holy people.", "Revelation 22:21"],
	["The LORD is my light and my salvation - so why should I be afraid?", "Psalm 27:1"],
	["Be still, and know that I am God!", "Psalm 46:10"],
	["Taste and see that the LORD is good. Oh, the joys of those who take refuge in him!", "Psalm 34:8"],
	["Shout with joy to the LORD, all the earth!", "Psalm 100:1"],
	["Take delight in the LORD, and he will give you your heart's desires.", "Psalm 37:4"],
	["God blesses those who work for peace, for they will be called the children of God.", "Matthew 5:9"],
	["God blesses those whose hearts are pure, for they will see God.", "Matthew 5:8"],
	["Humanly speaking, it is impossible. But with God everything is possible.", "Matthew 19:26"],
	["And be sure of this: I am with you always, even to the end of the age.", "Matthew 28:20"],
	["Let the children come to me. Don't stop them! For the Kingdom of God belongs to those who are like these children.", "Mark 10:14"],
	["I am the light of the world. If you follow me, you won't have to walk in darkness, because you will have the light that leads to life.", "John 8:12"],
	["Love each other. Just as I have loved you, you should love each other.", "John 13:34"],
	["If God is for us, who can ever be against us?", "Romans 8:31"],
	["Don't let evil conquer you, but conquer evil by doing good.", "Romans 12:21"],
	["Three things will last forever - faith, hope, and love - and the greatest of these is love.", "1 Corinthians 13:13"],
	["And do everything with love.", "1 Corinthians 16:14"],
	["Be kind to each other, tenderhearted, forgiving one another, just as God through Christ has forgiven you.", "Ephesians 4:32"],
	["Children, obey your parents because you belong to the Lord, for this is the right thing to do.", "Ephesians 6:1"],
	["Give all your worries and cares to God, for he cares about you.", "1 Peter 5:7"],
	["God is love.", "1 John 4:8"],
	["Those who trust in the LORD will find new strength. They will soar high on wings like eagles.", "Isaiah 40:31"],
	["Don't be afraid, for I am with you.", "Isaiah 41:10"],
	["Though I fall, I will rise again.", "Micah 7:8"],
	["The light shines in the darkness, and the darkness can never extinguish it.", "John 1:5"],
	["God is light, and there is no darkness in him at all.", "1 John 1:5"],
	["The thief's purpose is to steal and kill and destroy. My purpose is to give them a rich and satisfying life.", "John 10:10"],
	["I am leaving you with a gift - peace of mind and heart.", "John 14:27"],
	["Humble yourselves before God. Resist the devil, and he will flee from you.", "James 4:7"],
	["Put on all of God's armor so that you will be able to stand firm against all strategies of the devil.", "Ephesians 6:11"],
	["Stay alert! Watch out for your great enemy, the devil. He prowls around like a roaring lion, looking for someone to devour.", "1 Peter 5:8"],
	["The Spirit who lives in you is greater than the spirit who lives in the world.", "1 John 4:4"],
]

## Tyndale's terms for quoting the NLT (up to 500 verses) ask for this notice: shown small on the title.
const NOTICE := "Scripture quotations are taken from the Holy Bible, New Living Translation, Catholic Edition, copyright (c) 1996, 2004, 2015 by Tyndale House Foundation. Used by permission of Tyndale House Publishers, Carol Stream, Illinois 60188. All rights reserved."

## Said when a course is cleared (with a verse under it).
const PRAISE: Array[String] = [
	"Thanks be to God!", "Praise the Lord!", "Glory to God in the highest!", "Hallelujah!", "God is good!",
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


## Today's verse (the same one all day, a new one tomorrow): the title's.
static func of_the_day() -> Array:
	return VERSES[posmod(int(Time.get_unix_time_from_system() / 86400.0), VERSES.size())]


## A course clear's praise: "Praise the Lord!"
static func praise() -> String:
	return PRAISE[randi() % PRAISE.size()]


## A verse as one line of text: "words" - Where.
static func line(v: Array) -> String:
	return "\"%s\"  - %s" % [v[0], v[1]]
