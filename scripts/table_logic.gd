extends Node
## Table logic. Slots and roulette share the wallet and the bet; the skill
## pipeline's Luck stat bends both.

const SLOT_SYMBOLS: Array[Dictionary] = [
	{"name": "CHERRY", "weight": 30.0, "pay": 6, "tier": 0},
	{"name": "LEMON", "weight": 25.0, "pay": 10, "tier": 1},
	{"name": "BAR", "weight": 20.0, "pay": 16, "tier": 2},
	{"name": "BELL", "weight": 15.0, "pay": 25, "tier": 3},
	{"name": "SEVEN", "weight": 8.0, "pay": 50, "tier": 4},
	{"name": "WILD", "weight": 2.0, "pay": 100, "tier": 5},
]

const RED_NUMBERS := [
	1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36,
]

var _last: Dictionary = {}
var _spinning_slots: bool = false
var _spinning_roulette: bool = false

## Emitted when a table spin starts (the 3D cabinets animate on this) and when
## the result is final. interact() returns immediately; payout lands on finish.
signal spin_started(game: String, uid: int)
signal spin_finished(result: Dictionary)


func last_result() -> Dictionary:
	return _last


## Called by the player when they press E facing a machine. `uid` identifies
## the exact cabinet so only that one animates.
func interact(kind: String, uid: int = -1) -> void:
	match kind:
		"slot":
			_spin_slots(uid)
		"roulette":
			_spin_roulette(uid)
		"card":
			GameState.notice.emit("The card table opens once the house is awake.", 0)
		"bar":
			GameState.notice.emit("The bar is dry. Find the cellar key later.", 0)
		"exchange":
			GameState.begin_dump()
		_:
			GameState.notice.emit("Nothing happens.", 0)


func _spin_slots(uid: int) -> void:
	if _spinning_slots:
		return
	var bet := GameState.bet
	if not GameState.try_wager_sp(bet):
		return
	Sfx.play("slot_lever")
	_spinning_slots = true
	spin_started.emit("slots", uid)
	await get_tree().create_timer(1.45).timeout

	Sfx.play("reel_stop")
	var reels: Array[String] = [_roll_symbol(), _roll_symbol(), _roll_symbol()]
	var mult := _slot_multiplier(reels)
	mult *= Stats.get_stat("slot_payout")
	var win := int(round(float(bet) * mult))
	if win > 0:
		GameState.payout_sp(win)

	var line := " · ".join(reels)
	_last = {
		"ok": true, "game": "slots", "bet": bet, "reels": reels,
		"mult": mult, "win": win, "uid": uid,
	}
	print("TABLE slots bet=%d sp win=%d sp mult=%.2f reels=%s" % [bet, win, mult, line])

	if win <= 0:
		GameState.notice.emit("%s — no pay" % line, 2)
	elif win >= bet * 10:
		Sfx.play("jackpot")
		GameState.notice.emit("%s — JACKPOT +%s SP!" % [line, _fmt(win)], 1)
	else:
		Sfx.play("slot_win")
		GameState.notice.emit("%s — win +%s SP" % [line, _fmt(win)], 1)
	spinning_slots_done()


func spinning_slots_done() -> void:
	_spinning_slots = false
	spin_finished.emit(_last)


func _spin_roulette(uid: int) -> void:
	if _spinning_roulette:
		return
	var bet := GameState.bet
	if not GameState.try_wager_sp(bet):
		return
	Sfx.play("roulette_spin")
	_spinning_roulette = true
	spin_started.emit("roulette", uid)
	await get_tree().create_timer(2.35).timeout

	Sfx.play("ball_drop")

	# The wheel is European: 18 red, 18 black, one green zero. Luck eats into
	# the zero pocket, never past 0.3%.
	var green_chance := maxf(0.003, 1.0 / 37.0 - Stats.get_stat("roulette_luck"))
	var number := 0
	if randf() >= green_chance:
		number = randi_range(1, 36)
	var red: bool = number in RED_NUMBERS
	var color := "GREEN" if number == 0 else ("RED" if red else "BLACK")
	var win := 0
	if red:
		win = bet * 2
		GameState.payout_sp(win)

	_last = {
		"ok": true, "game": "roulette", "bet": bet, "number": number,
		"color": color, "win": win, "uid": uid,
	}
	print("TABLE roulette bet=%d sp number=%d color=%s win=%d sp" % [bet, number, color, win])

	if win > 0:
		Sfx.play("slot_win", 0.82)
		GameState.notice.emit("%s %d — win +%s SP" % [color, number, _fmt(win)], 1)
	else:
		GameState.notice.emit("%s %d — lose %s SP" % [color, number, _fmt(bet)], 2)
	_spinning_roulette = false
	spin_finished.emit(_last)


func _roll_symbol() -> String:
	var luck := Stats.get_stat("luck")
	var total := 0.0
	var weights: Array[float] = []
	for s in SLOT_SYMBOLS:
		var w: float = float(s.weight) * (1.0 + luck * float(s.tier) * 0.05)
		weights.append(w)
		total += w
	var roll := randf() * total
	var acc := 0.0
	for i in SLOT_SYMBOLS.size():
		acc += weights[i]
		if roll <= acc:
			return SLOT_SYMBOLS[i].name
	return SLOT_SYMBOLS[SLOT_SYMBOLS.size() - 1].name


func _slot_multiplier(reels: Array[String]) -> float:
	if reels[0] == reels[1] and reels[1] == reels[2]:
		for s in SLOT_SYMBOLS:
			if s.name == reels[0]:
				return float(s.pay)
		return 0.0
	# a pair of cherries returns the stake, keeps the reels from feeling dead
	if reels.count("CHERRY") == 2:
		return 2.0
	return 0.0


func _fmt(n: int) -> String:
	var text := str(n)
	var out := ""
	var count := 0
	for i in range(text.length() - 1, -1, -1):
		out = text[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
