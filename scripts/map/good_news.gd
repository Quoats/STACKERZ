class_name GoodNews extends MapMenu

## The Good News (an island's pause menu): the road to salvation in a few plain steps, a page each with its verse,
## read aloud - what God did, and what anyone can do about it, for someone hearing it for the first time.
## Left / right (or up / down) turns the page, a button goes on; it closes after the last.

const PAGES: Array[Array] = [  # [heading, plain words, verse]
	["God loves you", "God made you, and he loves you. You are never too small, and never too far away.", MapJudgment.SO_LOVED],
	["We have all sinned", "Every one of us has done wrong things. Sin keeps us apart from God, and we can't fix it by ourselves.", MapJudgment.ALL_SINNED],
	["Jesus died for you", "So God came to us. Jesus never sinned, but he took the blame for our sins on the cross.", MapJudgment.WHILE_SINNERS],
	["He is alive!", "Three days later the tomb was empty. Jesus rose from the dead. Death has lost!", ["He was buried, and he was raised from the dead on the third day, just as the Scriptures said.", "1 Corinthians 15:4"]],
	["It is a gift", "You can't earn it by being good enough. You receive it, like a present.", MapJudgment.BY_GRACE],
	["Trust in him", "Tell God you are sorry, turn away from sin, and put your trust in Jesus.", ["If you openly declare that Jesus is Lord and believe in your heart that God raised him from the dead, you will be saved.", "Romans 10:9"]],
	["A prayer you can pray", "Lord Jesus, thank you for loving me. I am sorry for my sins. Thank you for dying for me and rising again. I trust you. Please forgive me, and help me follow you. Amen.", ["Everyone who calls on the name of the LORD will be saved.", "Romans 10:13"]],
	["Walk with him every day", "Talk to God in prayer, read the Bible, go to church, love the people around you, and tell your family about Jesus.", ["But to all who believed him and accepted him, he gave the right to become children of God.", "John 1:12"]],
]


func _init(p_map, p_slot: int) -> void:
	super(p_map, p_slot)
	_read()


func title() -> String:
	return "The Good News"


func lines() -> Array:
	var p: Array = PAGES[sel]
	return ["%s   (%d / %d)" % [p[0], sel + 1, PAGES.size()], "", Scripture.wrapped(p[1]), "", Scripture.verse_rows(p[2]), "",
		"Next page" if sel < PAGES.size() - 1 else "Amen"]


func selected() -> int:
	return 6


## What a page says aloud.
static func spoken(i: int) -> String:
	var p: Array = PAGES[i]
	return "%s. %s %s. %s" % [str(p[0]).trim_suffix("!"), p[1], p[2][1], p[2][0]]


## Read on the machine of whoever opened it (nobody else's voice talks over their game).
func _read() -> void:
	if map._is_mine(slot):
		Voice.say(spoken(sel), "book")


func step(f: InputFrame) -> bool:
	var turn := _horizontal(f)
	var dy := _vertical(f)
	if turn == 0:
		turn = dy
	if _back(f) or (_confirm(f) and sel == PAGES.size() - 1):
		if map._is_mine(slot):
			Voice.stop("book")
		MapMenus.sfx(&"ui_back")
		return true
	if _confirm(f):
		turn = 1
	var to := clampi(sel + turn, 0, PAGES.size() - 1)
	if to != sel:
		sel = to
		MapMenus.sfx(&"ui_move")
		_read()
	return false
