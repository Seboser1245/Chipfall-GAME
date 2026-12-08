extends SceneTree
## Headless progression model for the balance pass. It uses the same XP formula
## and denomination mix as the live game and prints when a given play style
## reaches the level milestones, so the 45-60 minute first run can be checked
## without playing it.

const DENOMS := [[1.0, 0.862], [5.0, 0.08], [25.0, 0.04], [100.0, 0.018]]


func _initialize() -> void:
	var base: float = 34.0
	var growth: float = 1.225
	var sp_per_level: int = 2
	var avg_xp: float = 0.0
	for pair in DENOMS:
		var value: float = float(pair[0])
		var weight: float = float(pair[1])
		avg_xp += weight * (0.25 + sqrt(value) * 0.6)
	print("BALANCE xp_base=%.0f growth=%.3f sp_per_level=%d avg_xp_per_chip=%.3f" % [
		base, growth, sp_per_level, avg_xp])

	for profile in [
		{"name": "hand x1", "cps": 2.2, "per": 1.0},
		{"name": "hand x2", "cps": 2.2, "per": 2.0},
		{"name": "hand x4", "cps": 2.2, "per": 4.0},
		{"name": "magnet x10", "cps": 0.8, "per": 10.0},
		{"name": "magnet x20", "cps": 0.8, "per": 20.0},
	]:
		_sim(str(profile["name"]), float(profile["cps"]), float(profile["per"]),
			base, growth, sp_per_level, avg_xp)
	quit()


func _sim(label: String, clicks_per_sec: float, chips_per_click: float,
		base: float, growth: float, sp_per_level: int, avg_xp: float) -> void:
	var xp_rate: float = clicks_per_sec * chips_per_click * avg_xp
	var level: int = 1
	var xp: float = 0.0
	var sp: int = 0
	var marks: Array[String] = []
	for minute in range(1, 121):
		xp += xp_rate * 60.0
		while xp >= base * pow(growth, float(level - 1)):
			xp -= base * pow(growth, float(level - 1))
			level += 1
			sp += sp_per_level
			if level in [10, 20, 30, 40, 50]:
				marks.append("L%d@%dm(%dSP)" % [level, minute, sp])
	print("BALANCE %-11s xp/s=%6.2f  %s" % [label, xp_rate, "  ".join(marks)])
