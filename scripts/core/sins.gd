class_name Sins extends RefCounted

## Unkind words in chat (a sin, as in real life: Ephesians 4:29): cursing, insults, and taking the Lord's name in
## vain. Net's chat checks each line on the host (or offline): the words are hidden with stars, and the one who
## said them gets a dark deed on the same tick on every machine (a lockstep event: MapFaith.sin_event).

const CURSES := ["damn", "dammit", "damnit", "crap", "shit", "fuck", "bitch", "bastard", "ass", "asshole", "dick",
	"piss", "pissed", "wtf", "stfu", "fml", "hell", "frick", "freaking", "sucks"]
const STARTS := ["fuck", "shit", "bitch", "asshol", "bastard", "damn", "goddam"]  # (any word starting so: its forms too)
const INSULTS := ["stupid", "idiot", "dumb", "dummy", "loser", "moron", "ugly", "trash", "worthless", "pathetic", "noob"]
const PHRASES := ["shut up", "hate you", "kill yourself", "kys", "you suck", "nobody likes you",
	"oh my god", "omg", "omfg", "god damn", "for christ's sake"]  # (never "Jesus Christ" alone: His name said in love is welcome)
## Kind words (a good deed: Proverbs 16:24): thanks, sorry, encouragement, a blessing.
const KIND := ["thank you", "thanks", "thx", "ty", "sorry", "god bless", "bless you", "love you", "good job", "gj",
	"well done", "nice job", "great job", "you can do it", "amen", "praise god", "praise the lord", "jesus loves you",
	"god loves you", "nice one", "you got this", "forgive me", "i forgive you"]
const KIND_WHY := "Kind words: \"Kind words are like honey - sweet to the soul and healthy for the body.\" - Proverbs 16:24"
const WHY := "Unkind words: \"Don't use foul or abusive language. Let everything you say be good and helpful.\" - Ephesians 4:29"


static func _words(text: String) -> PackedStringArray:
	var clean := ""
	for ch in text.to_lower():
		clean += ch if (ch >= "a" and ch <= "z") or ch == "'" else " "
	return clean.split(" ", false)


static func _bad_word(w: String) -> bool:
	if w in CURSES or w in INSULTS:
		return true
	for s in STARTS:
		if w.begins_with(s):
			return true
	return false


## A line with kind words in it (and none unkind)?
static func kind(text: String) -> bool:
	if unkind(text):
		return false
	var flat := " " + " ".join(_words(text)) + " "
	for ph: String in KIND:
		if flat.contains(" " + " ".join(_words(ph)) + " "):
			return true
	return false


## A line with unkind words in it?
static func unkind(text: String) -> bool:
	for w in _words(text):
		if _bad_word(w):
			return true
	var flat := " " + " ".join(_words(text)) + " "
	for ph: String in PHRASES:
		if flat.contains(" " + " ".join(_words(ph)) + " "):
			return true
	return false


## The line with its unkind words starred out.
static func censor(text: String) -> String:
	var out := ""
	var word := ""
	for i in text.length() + 1:
		var ch := text[i] if i < text.length() else " "
		var letter := (ch.to_lower() >= "a" and ch.to_lower() <= "z") or ch == "'"
		if letter:
			word += ch
			continue
		if word != "":
			out += "*".repeat(word.length()) if _bad_word(word.to_lower()) else word
			word = ""
		if i < text.length():
			out += ch
	for ph: String in PHRASES:  # (phrases too, as typed)
		var at := out.to_lower().find(ph)
		while at >= 0:
			out = out.substr(0, at) + "*".repeat(ph.length()) + out.substr(at + ph.length())
			at = out.to_lower().find(ph)
	return out
