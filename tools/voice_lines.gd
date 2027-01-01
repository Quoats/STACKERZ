extends Node

## Every line the game reads aloud, as Voice.pieces (players' names as {n}): written to the path after "--"
## (JSON: key -> the sentence). tools/make_voice.py records them. Run:
##   godot --headless --path . res://tools/voice_lines.tscn -- out.json

const N := ["Ann", "Bob"]


func _ready() -> void:
	var lines: Array[String] = []
	var read := func(v: Array, before := "") -> String:
		return ("%s " % before if before != "" else "") + "%s. %s" % [v[1], v[0]]
	for v: Array in Scripture.VERSES + Scripture.MORE:  # (the scrolls': an island's, a level's)
		lines.append(read.call(v))
	for f: Array in MapFaith.FRUITS:
		lines.append(read.call(MapFaith.FRUIT_VERSE, "The fruit of the Spirit: %s." % f[0]))
	for a: Array in MapFaith.ARMOR:
		lines.append(read.call(MapFaith.ARMOR_VERSE, "The Armor of God: the %s." % a[0]))
	lines.append("The faithful love of the LORD never ends! Lamentations chapter 3, verse 22.")
	lines.append("%s is forgiven. %s. %s" % [N[0], MapFaith.FORGIVEN[1], MapFaith.FORGIVEN[0]])
	# The sins (world.gd, map_faith.gd, chat).
	lines.append("%s knocked out %s - hurting others. \"Love your neighbor as yourself.\" - Matthew 22:39" % N)
	lines.append("%s left %s in their bubble with no help: neglect. \"Share each other's burdens.\" - Galatians 6:2" % N)
	lines.append("%s took the Deceiver's fake gold - a lie!" % N[0])
	lines.append("%s took the Deceiver's gold (%d coins)." % [N[0], 30])
	lines.append("%s took a fruit without paying: stealing. \"You must not steal.\" - Exodus 20:15" % N[0])
	lines.append("%s threw %s into harm: hurting others. \"Love your neighbor as yourself.\" - Mark 12:31" % N)
	lines.append("%s threw a pet into harm: cruelty. \"The godly care for their animals.\" - Proverbs 12:10" % N[0])
	lines.append("%s: %s" % [N[0], Sins.WHY])
	for i in GoodNews.PAGES.size():
		lines.append(GoodNews.spoken(i))
	# The Great White Throne (map_judgment.gd).
	var J := MapJudgment
	lines.append(J.PROMPT.get_slice("\n", 0))
	lines.append("%s: not yet. %s. %s" % [N[0], J.KNOCK[1], J.KNOCK[0]])
	lines.append("%s believes. The chains fall away." % N[0])
	var head := "%s's Book is opened.   Light: %d     Dark: %d" % [N[0], 3, 5]
	lines.append("Before the great white throne, every Book is opened.\n%s" % Scripture.line(J.OPENED))
	lines.append("%s\n%s chose the way of the Dark. The scale falls hard.\n%s" % [head, N[0], Scripture.line(J.WAGES)])
	lines.append("%s\nNot one dark deed written - and yet:\n%s" % [head, Scripture.line(J.FOOLING)])
	lines.append("%s\nAll that good - and still the scale falls. Good deeds can't wash away the dark." % head)
	lines.append("Every heart is burdened. No one is righteous - not even one.\n%s" % Scripture.line(J.ALL_SINNED))
	lines.append("No good deed was ever enough to lift it. Only One could.")
	for v in [J.SO_LOVED, J.WHILE_SINNERS, J.BY_GRACE, J.THE_WAY]:
		lines.append(Scripture.line(v))
	lines.append("\"It is finished!\" - John 19:30\nThe chains are broken. Jesus saves - because Jesus is love.")
	lines.append("%s: not yet. The door stays open - come back before the throne any time.\n%s" % [", ".join(N), Scripture.line(J.KNOCK)])
	lines.append("THE END - and the beginning.\nKeep walking in the Light: pray, read the Bible, and talk with your family about Jesus.")
	var out := {}
	for l in lines:
		for p in Voice.pieces(l, N):
			out[Voice.key(p)] = p
	var args := OS.get_cmdline_user_args()
	var f := FileAccess.open(args[0] if not args.is_empty() else "user://voice_lines.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("voice lines: %d pieces from %d lines" % [out.size(), lines.size()])
	get_tree().quit()
