extends Resource
class_name SkillTreeData

## 7 branches, ~17 nodes each = ~119 nodes total.
## Each node has: id, name, description, cost (SP), max_level, position (x,y for constellation),
## parent_ids (prerequisites), and a list of stat modifiers (flat/factor, source=node_id).

## Branch layout (constellation positions are rough; UI will pan/zoom):
##   0: REACH        - collect radius, pickup capacity, inventory
##   1: LUCK         - luck, crit_chance, crit_mult
##   2: SPEED        - move_speed, sprint_mult
##   3: VALUE        - chip_value, xp_gain
##   4: MACHINES     - slot payout, auto-scoop, machine tools
##   5: MAGNET       - the magnet tool: pull count, radius, recharge, storage
##   6: PRESTIGE     - prestige bonuses, rebirth multipliers (unlocks late)
##
## Costs grow with each level bought (see `node_cost`), so upgrades get
## steadily harder instead of letting a lucky SP streak buy the whole tree.

const BRANCH_NAMES := [
	"REACH", "LUCK", "SPEED", "VALUE", "MACHINES", "MAGNET", "PRESTIGE"
]

const BRANCH_COLORS := [
	Color(0.4, 0.8, 1.0),   # Reach - cyan
	Color(1.0, 0.75, 0.3),  # Luck - amber
	Color(0.6, 1.0, 0.5),   # Speed - green
	Color(1.0, 0.9, 0.4),   # Value - gold
	Color(0.45, 0.95, 0.8), # Machines - teal
	Color(0.32, 0.82, 1.0), # Magnet - electric blue
	Color(0.9, 0.3, 0.3),   # Prestige - red
]


## Cost of the next purchase of a node. Base cost is the first level; every
## further level multiplies it, so maxing a node is a real investment.
func node_cost(node: Dictionary, level: int) -> int:
	var base := maxi(1, int(node.get("cost", 1)))
	if level <= 0:
		return base
	var scaled := int(round(float(base) * pow(1.6, float(level))))
	return maxi(base + level, scaled)

## Node definition: {id, branch, tier, name, desc, cost, max_level, pos, parents, mods}
## mods = Array of {stat, flat, factor}
const NODES := [
	# ============ REACH (branch 0) ============
	{
		"id": "reach_1", "branch": 0, "tier": 0,
		"name": "Long Fingers", "desc": "+0.5 m collect reach",
		"cost": 1, "max_level": 5,
		"pos": Vector2(-300, -200),
		"parents": [],
		"mods": [{"stat": "collect_reach", "flat": 0.5, "factor": 1.0}]
	},
	{
		"id": "reach_2", "branch": 0, "tier": 1,
		"name": "Greedy Grip", "desc": "+1 chip per click (pickup capacity)",
		"cost": 2, "max_level": 3,
		"pos": Vector2(-300, -100),
		"parents": ["reach_1"],
		"mods": [{"stat": "pickup_capacity", "flat": 1.0, "factor": 1.0}]
	},
	{
		"id": "reach_3", "branch": 0, "tier": 1,
		"name": "Deep Pockets", "desc": "+10 inventory capacity",
		"cost": 2, "max_level": 5,
		"pos": Vector2(-200, -150),
		"parents": ["reach_1"],
		"mods": [{"stat": "inventory_capacity", "flat": 10.0, "factor": 1.0}]
	},
	{
		"id": "reach_4", "branch": 0, "tier": 2,
		"name": "Vacuum Seal", "desc": "Suction 20% faster, 15% higher max speed",
		"cost": 3, "max_level": 3,
		"pos": Vector2(-300, 0),
		"parents": ["reach_2"],
		"mods": [
			{"stat": "suction_accel", "flat": 0.0, "factor": 1.2},
			{"stat": "max_suction_speed", "flat": 0.0, "factor": 1.15}
		]
	},
	{
		"id": "reach_5", "branch": 0, "tier": 2,
		"name": "Hoarder's Stack", "desc": "+25 inventory capacity",
		"cost": 3, "max_level": 3,
		"pos": Vector2(-150, -50),
		"parents": ["reach_3"],
		"mods": [{"stat": "inventory_capacity", "flat": 25.0, "factor": 1.0}]
	},
	{
		"id": "reach_6", "branch": 0, "tier": 3,
		"name": "Event Horizon", "desc": "Pickup capacity ×1.5 (more chips per click)",
		"cost": 5, "max_level": 2,
		"pos": Vector2(-300, 100),
		"parents": ["reach_4", "reach_5"],
		"mods": [{"stat": "pickup_capacity", "flat": 0.0, "factor": 1.5}]
	},
	{
		"id": "reach_7", "branch": 0, "tier": 3,
		"name": "Infinite Pockets", "desc": "Inventory capacity ×2.0",
		"cost": 5, "max_level": 1,
		"pos": Vector2(-100, 50),
		"parents": ["reach_5"],
		"mods": [{"stat": "inventory_capacity", "flat": 0.0, "factor": 2.0}]
	},
	{
		"id": "reach_8", "branch": 0, "tier": 0,
		"name": "Magnetic Touch", "desc": "+0.3 m collect reach",
		"cost": 1, "max_level": 5,
		"pos": Vector2(-400, -150),
		"parents": [],
		"mods": [{"stat": "collect_reach", "flat": 0.3, "factor": 1.0}]
	},
	{
		"id": "reach_9", "branch": 0, "tier": 1,
		"name": "Wide Arc", "desc": "+0.4 m collect reach",
		"cost": 2, "max_level": 3,
		"pos": Vector2(-400, -50),
		"parents": ["reach_8"],
		"mods": [{"stat": "collect_reach", "flat": 0.4, "factor": 1.0}]
	},
	{
		"id": "reach_10", "branch": 0, "tier": 2,
		"name": "Gravity Well", "desc": "Suction accel ×1.3, max speed ×1.2",
		"cost": 3, "max_level": 2,
		"pos": Vector2(-400, 50),
		"parents": ["reach_9"],
		"mods": [
			{"stat": "suction_accel", "flat": 0.0, "factor": 1.3},
			{"stat": "max_suction_speed", "flat": 0.0, "factor": 1.2}
		]
	},
	{
		"id": "reach_11", "branch": 0, "tier": 3,
		"name": "Singularity", "desc": "Collect reach ×1.5, +2 chips per click",
		"cost": 6, "max_level": 1,
		"pos": Vector2(-400, 150),
		"parents": ["reach_10", "reach_6"],
		"mods": [
			{"stat": "collect_reach", "flat": 0.0, "factor": 1.5},
			{"stat": "pickup_capacity", "flat": 2.0, "factor": 1.0}
		]
	},
	{
		"id": "reach_12", "branch": 0, "tier": 1,
		"name": "Quick Swap", "desc": "Respawn delay -15%",
		"cost": 2, "max_level": 3,
		"pos": Vector2(-200, 0),
		"parents": ["reach_1"],
		"mods": [{"stat": "respawn_delay", "flat": 0.0, "factor": 0.85}]
	},
	{
		"id": "reach_13", "branch": 0, "tier": 2,
		"name": "Instant Return", "desc": "Respawn delay ×0.5",
		"cost": 4, "max_level": 1,
		"pos": Vector2(-200, 100),
		"parents": ["reach_12"],
		"mods": [{"stat": "respawn_delay", "flat": 0.0, "factor": 0.5}]
	},
	{
		"id": "reach_14", "branch": 0, "tier": 0,
		"name": "Pocket Lint", "desc": "Start with +5 inventory",
		"cost": 1, "max_level": 1,
		"pos": Vector2(-100, -200),
		"parents": [],
		"mods": [{"stat": "inventory_capacity", "flat": 5.0, "factor": 1.0}]
	},
	{
		"id": "reach_15", "branch": 0, "tier": 2,
		"name": "Bottomless", "desc": "Inventory capacity +50",
		"cost": 4, "max_level": 1,
		"pos": Vector2(-100, 150),
		"parents": ["reach_7"],
		"mods": [{"stat": "inventory_capacity", "flat": 50.0, "factor": 1.0}]
	},
	{
		"id": "reach_16", "branch": 0, "tier": 3,
		"name": "Chip Black Hole", "desc": "All reach/capacity stats ×1.25",
		"cost": 8, "max_level": 1,
		"pos": Vector2(-300, 200),
		"parents": ["reach_11", "reach_13"],
		"mods": [
			{"stat": "collect_reach", "flat": 0.0, "factor": 1.25},
			{"stat": "pickup_capacity", "flat": 0.0, "factor": 1.25},
			{"stat": "suction_accel", "flat": 0.0, "factor": 1.25},
			{"stat": "max_suction_speed", "flat": 0.0, "factor": 1.25}
		]
	},
	{
		"id": "reach_17", "branch": 0, "tier": 1,
		"name": "Sticky Fingers", "desc": "Chips fly 20% faster to you",
		"cost": 2, "max_level": 2,
		"pos": Vector2(-500, -100),
		"parents": [],
		"mods": [{"stat": "max_suction_speed", "flat": 0.0, "factor": 1.2}]
	},
	{
		"id": "hand_1", "branch": 0, "tier": 0,
		"name": "Two-Handed Grab", "desc": "Grab 2 chips per click instead of 1 (min 10 SP).",
		"cost": 10, "max_level": 1,
		"pos": Vector2(-500, 220),
		"parents": [],
		"mods": [{"stat": "hand_pull", "flat": 1.0, "factor": 1.0}]
	},
	{
		"id": "reach_18", "branch": 0, "tier": 1,
		"name": "Double Scoop", "desc": "+1 chip per hand click",
		"cost": 3, "max_level": 3,
		"pos": Vector2(-600, 40),
		"parents": ["reach_2"],
		"mods": [{"stat": "hand_pull", "flat": 1.0, "factor": 1.0}]
	},
	{
		"id": "reach_19", "branch": 0, "tier": 2,
		"name": "Full Hands", "desc": "+2 chips per hand click",
		"cost": 6, "max_level": 2,
		"pos": Vector2(-600, 140),
		"parents": ["reach_18"],
		"mods": [{"stat": "hand_pull", "flat": 2.0, "factor": 1.0}]
	},
	{
		"id": "reach_20", "branch": 0, "tier": 3,
		"name": "Chip Broom", "desc": "Hand grab ×2.0",
		"cost": 8, "max_level": 1,
		"pos": Vector2(-520, 260),
		"parents": ["reach_19", "reach_6"],
		"mods": [{"stat": "hand_pull", "flat": 0.0, "factor": 2.0}]
	},
	{
		"id": "reach_21", "branch": 0, "tier": 1,
		"name": "Quick Hands", "desc": "+2 chips per click",
		"cost": 2, "max_level": 3,
		"pos": Vector2(-700, -60),
		"parents": ["reach_2"],
		"mods": [{"stat": "pickup_capacity", "flat": 2.0, "factor": 1.0}]
	},

	# ============ LUCK (branch 1) ============
	{
		"id": "luck_1", "branch": 1, "tier": 0,
		"name": "Lucky Charm", "desc": "+0.02 base luck",
		"cost": 1, "max_level": 5,
		"pos": Vector2(-50, -200),
		"parents": [],
		"mods": [{"stat": "luck", "flat": 0.02, "factor": 1.0}]
	},
	{
		"id": "luck_2", "branch": 1, "tier": 1,
		"name": "Critical Eye", "desc": "+1% crit chance, +0.2 crit multiplier",
		"cost": 2, "max_level": 4,
		"pos": Vector2(-50, -100),
		"parents": ["luck_1"],
		"mods": [
			{"stat": "crit_chance", "flat": 0.01, "factor": 1.0},
			{"stat": "crit_mult", "flat": 0.2, "factor": 1.0}
		]
	},
	{
		"id": "luck_3", "branch": 1, "tier": 1,
		"name": "Fortune's Favor", "desc": "+0.03 luck",
		"cost": 2, "max_level": 3,
		"pos": Vector2(50, -150),
		"parents": ["luck_1"],
		"mods": [{"stat": "luck", "flat": 0.03, "factor": 1.0}]
	},
	{
		"id": "luck_4", "branch": 1, "tier": 2,
		"name": "Loaded Dice", "desc": "Crit chance ×1.5, crit mult +0.5",
		"cost": 3, "max_level": 2,
		"pos": Vector2(-50, 0),
		"parents": ["luck_2"],
		"mods": [
			{"stat": "crit_chance", "flat": 0.0, "factor": 1.5},
			{"stat": "crit_mult", "flat": 0.5, "factor": 1.0}
		]
	},
	{
		"id": "luck_5", "branch": 1, "tier": 2,
		"name": "Golden Touch", "desc": "+0.05 luck, chip value +5%",
		"cost": 3, "max_level": 2,
		"pos": Vector2(100, -50),
		"parents": ["luck_3"],
		"mods": [
			{"stat": "luck", "flat": 0.05, "factor": 1.0},
			{"stat": "chip_value", "flat": 0.0, "factor": 1.05}
		]
	},
	{
		"id": "luck_6", "branch": 1, "tier": 3,
		"name": "Impossible Odds", "desc": "Luck ×2.0, crit chance ×2.0",
		"cost": 6, "max_level": 1,
		"pos": Vector2(-50, 100),
		"parents": ["luck_4", "luck_5"],
		"mods": [
			{"stat": "luck", "flat": 0.0, "factor": 2.0},
			{"stat": "crit_chance", "flat": 0.0, "factor": 2.0}
		]
	},
	{
		"id": "luck_7", "branch": 1, "tier": 3,
		"name": "Lady Luck's Kiss", "desc": "Crit mult +1.0, chip value ×1.25",
		"cost": 6, "max_level": 1,
		"pos": Vector2(150, 50),
		"parents": ["luck_5"],
		"mods": [
			{"stat": "crit_mult", "flat": 1.0, "factor": 1.0},
			{"stat": "chip_value", "flat": 0.0, "factor": 1.25}
		]
	},
	{
		"id": "luck_8", "branch": 1, "tier": 0,
		"name": "Four-Leaf Clover", "desc": "+0.015 luck",
		"cost": 1, "max_level": 3,
		"pos": Vector2(-150, -200),
		"parents": [],
		"mods": [{"stat": "luck", "flat": 0.015, "factor": 1.0}]
	},
	{
		"id": "luck_9", "branch": 1, "tier": 1,
		"name": "Rabbit's Foot", "desc": "+2% crit chance",
		"cost": 2, "max_level": 2,
		"pos": Vector2(-150, -100),
		"parents": ["luck_8"],
		"mods": [{"stat": "crit_chance", "flat": 0.02, "factor": 1.0}]
	},
	{
		"id": "luck_10", "branch": 1, "tier": 2,
		"name": "Loaded Chamber", "desc": "Crit mult +0.3",
		"cost": 3, "max_level": 2,
		"pos": Vector2(-150, 0),
		"parents": ["luck_9"],
		"mods": [{"stat": "crit_mult", "flat": 0.3, "factor": 1.0}]
	},
	{
		"id": "luck_11", "branch": 1, "tier": 3,
		"name": "Destiny's Dice", "desc": "All luck/crit stats ×1.3",
		"cost": 7, "max_level": 1,
		"pos": Vector2(-150, 100),
		"parents": ["luck_6", "luck_10"],
		"mods": [
			{"stat": "luck", "flat": 0.0, "factor": 1.3},
			{"stat": "crit_chance", "flat": 0.0, "factor": 1.3},
			{"stat": "crit_mult", "flat": 0.0, "factor": 1.3}
		]
	},
	{
		"id": "luck_12", "branch": 1, "tier": 1,
		"name": "Serendipity", "desc": "+0.025 luck, +0.1 crit mult",
		"cost": 2, "max_level": 2,
		"pos": Vector2(50, -200),
		"parents": [],
		"mods": [
			{"stat": "luck", "flat": 0.025, "factor": 1.0},
			{"stat": "crit_mult", "flat": 0.1, "factor": 1.0}
		]
	},
	{
		"id": "luck_13", "branch": 1, "tier": 2,
		"name": "Miracle Worker", "desc": "Crit chance +3%, luck +0.04",
		"cost": 4, "max_level": 1,
		"pos": Vector2(50, 0),
		"parents": ["luck_12"],
		"mods": [
			{"stat": "crit_chance", "flat": 0.03, "factor": 1.0},
			{"stat": "luck", "flat": 0.04, "factor": 1.0}
		]
	},
	{
		"id": "luck_14", "branch": 1, "tier": 3,
		"name": "Divine Providence", "desc": "Chip value ×1.5, xp_gain ×1.25",
		"cost": 8, "max_level": 1,
		"pos": Vector2(50, 150),
		"parents": ["luck_7", "luck_11"],
		"mods": [
			{"stat": "chip_value", "flat": 0.0, "factor": 1.5},
			{"stat": "xp_gain", "flat": 0.0, "factor": 1.25}
		]
	},
	{
		"id": "luck_15", "branch": 1, "tier": 1,
		"name": "Hot Streak", "desc": "After a crit, next chip has +50% value (handled in game logic)",
		"cost": 3, "max_level": 1,
		"pos": Vector2(-250, -150),
		"parents": ["luck_1"],
		"mods": []
	},
	{
		"id": "luck_16", "branch": 1, "tier": 2,
		"name": "Jackpot Hunter", "desc": "100-value chips 2× more common",
		"cost": 4, "max_level": 1,
		"pos": Vector2(-250, -50),
		"parents": ["luck_15"],
		"mods": []
	},
	{
		"id": "luck_17", "branch": 1, "tier": 3,
		"name": "Reality Warper", "desc": "All luck branch effects ×1.5",
		"cost": 10, "max_level": 1,
		"pos": Vector2(-50, 200),
		"parents": ["luck_11", "luck_14"],
		"mods": [
			{"stat": "luck", "flat": 0.0, "factor": 1.5},
			{"stat": "crit_chance", "flat": 0.0, "factor": 1.5},
			{"stat": "crit_mult", "flat": 0.0, "factor": 1.5}
		]
	},

	# ============ SPEED (branch 2) ============
	{
		"id": "speed_1", "branch": 2, "tier": 0,
		"name": "Light Footed", "desc": "+1.0 move speed",
		"cost": 1, "max_level": 5,
		"pos": Vector2(200, -200),
		"parents": [],
		"mods": [{"stat": "move_speed", "flat": 1.0, "factor": 1.0}]
	},
	{
		"id": "speed_2", "branch": 2, "tier": 1,
		"name": "Sprinter", "desc": "+0.2 sprint multiplier",
		"cost": 2, "max_level": 3,
		"pos": Vector2(200, -100),
		"parents": ["speed_1"],
		"mods": [{"stat": "sprint_mult", "flat": 0.2, "factor": 1.0}]
	},
	{
		"id": "speed_3", "branch": 2, "tier": 1,
		"name": "Marathon Runner", "desc": "+0.5 move speed",
		"cost": 2, "max_level": 3,
		"pos": Vector2(300, -150),
		"parents": ["speed_1"],
		"mods": [{"stat": "move_speed", "flat": 0.5, "factor": 1.0}]
	},
	{
		"id": "speed_4", "branch": 2, "tier": 2,
		"name": "Track Star", "desc": "Move speed ×1.2, sprint mult ×1.15",
		"cost": 3, "max_level": 2,
		"pos": Vector2(200, 0),
		"parents": ["speed_2"],
		"mods": [
			{"stat": "move_speed", "flat": 0.0, "factor": 1.2},
			{"stat": "sprint_mult", "flat": 0.0, "factor": 1.15}
		]
	},
	{
		"id": "speed_5", "branch": 2, "tier": 2,
		"name": "Wind Walker", "desc": "+1.5 move speed, +0.3 sprint mult",
		"cost": 3, "max_level": 2,
		"pos": Vector2(350, -50),
		"parents": ["speed_3"],
		"mods": [
			{"stat": "move_speed", "flat": 1.5, "factor": 1.0},
			{"stat": "sprint_mult", "flat": 0.3, "factor": 1.0}
		]
	},
	{
		"id": "speed_6", "branch": 2, "tier": 3,
		"name": "Blur", "desc": "Move speed ×1.5, sprint ×1.3",
		"cost": 5, "max_level": 1,
		"pos": Vector2(200, 100),
		"parents": ["speed_4", "speed_5"],
		"mods": [
			{"stat": "move_speed", "flat": 0.0, "factor": 1.5},
			{"stat": "sprint_mult", "flat": 0.0, "factor": 1.3}
		]
	},
	{
		"id": "speed_7", "branch": 2, "tier": 3,
		"name": "Teleport Step", "desc": "Move speed +5, sprint mult +0.5",
		"cost": 5, "max_level": 1,
		"pos": Vector2(400, 50),
		"parents": ["speed_5"],
		"mods": [
			{"stat": "move_speed", "flat": 5.0, "factor": 1.0},
			{"stat": "sprint_mult", "flat": 0.5, "factor": 1.0}
		]
	},
	{
		"id": "speed_8", "branch": 2, "tier": 0,
		"name": "Quick Step", "desc": "+0.5 move speed",
		"cost": 1, "max_level": 3,
		"pos": Vector2(100, -200),
		"parents": [],
		"mods": [{"stat": "move_speed", "flat": 0.5, "factor": 1.0}]
	},
	{
		"id": "speed_9", "branch": 2, "tier": 1,
		"name": "Dash", "desc": "+0.15 sprint multiplier",
		"cost": 2, "max_level": 2,
		"pos": Vector2(100, -100),
		"parents": ["speed_8"],
		"mods": [{"stat": "sprint_mult", "flat": 0.15, "factor": 1.0}]
	},
	{
		"id": "speed_10", "branch": 2, "tier": 2,
		"name": "Flow State", "desc": "Move speed ×1.15, sprint ×1.1",
		"cost": 3, "max_level": 2,
		"pos": Vector2(100, 0),
		"parents": ["speed_9"],
		"mods": [
			{"stat": "move_speed", "flat": 0.0, "factor": 1.15},
			{"stat": "sprint_mult", "flat": 0.0, "factor": 1.1}
		]
	},
	{
		"id": "speed_11", "branch": 2, "tier": 3,
		"name": "Speed Force", "desc": "All speed stats ×1.25",
		"cost": 6, "max_level": 1,
		"pos": Vector2(100, 100),
		"parents": ["speed_6", "speed_10"],
		"mods": [
			{"stat": "move_speed", "flat": 0.0, "factor": 1.25},
			{"stat": "sprint_mult", "flat": 0.0, "factor": 1.25}
		]
	},
	{
		"id": "speed_12", "branch": 2, "tier": 1,
		"name": "Low Gravity", "desc": "Gravity -20%",
		"cost": 2, "max_level": 2,
		"pos": Vector2(0, -150),
		"parents": ["speed_1"],
		"mods": [{"stat": "gravity", "flat": 0.0, "factor": 0.8}]
	},
	{
		"id": "speed_13", "branch": 2, "tier": 2,
		"name": "Moon Walk", "desc": "Gravity ×0.5",
		"cost": 4, "max_level": 1,
		"pos": Vector2(0, -50),
		"parents": ["speed_12"],
		"mods": [{"stat": "gravity", "flat": 0.0, "factor": 0.5}]
	},
	{
		"id": "speed_14", "branch": 2, "tier": 3,
		"name": "Zero-G", "desc": "No gravity, move speed +3",
		"cost": 8, "max_level": 1,
		"pos": Vector2(0, 100),
		"parents": ["speed_13", "speed_11"],
		"mods": [
			{"stat": "gravity", "flat": 0.0, "factor": 0.0},
			{"stat": "move_speed", "flat": 3.0, "factor": 1.0}
		]
	},
	{
		"id": "speed_15", "branch": 2, "tier": 1,
		"name": "Accelerator", "desc": "Acceleration +20",
		"cost": 2, "max_level": 2,
		"pos": Vector2(400, -150),
		"parents": ["speed_1"],
		"mods": [{"stat": "acceleration", "flat": 20.0, "factor": 1.0}]
	},
	{
		"id": "speed_16", "branch": 2, "tier": 2,
		"name": "Instant Velocity", "desc": "Acceleration ×2.0",
		"cost": 4, "max_level": 1,
		"pos": Vector2(400, -50),
		"parents": ["speed_15"],
		"mods": [{"stat": "acceleration", "flat": 0.0, "factor": 2.0}]
	},
	{
		"id": "speed_17", "branch": 2, "tier": 3,
		"name": "Light Speed", "desc": "All movement stats ×1.5",
		"cost": 10, "max_level": 1,
		"pos": Vector2(300, 200),
		"parents": ["speed_7", "speed_14", "speed_16"],
		"mods": [
			{"stat": "move_speed", "flat": 0.0, "factor": 1.5},
			{"stat": "sprint_mult", "flat": 0.0, "factor": 1.5},
			{"stat": "acceleration", "flat": 0.0, "factor": 1.5},
			{"stat": "gravity", "flat": 0.0, "factor": 0.5}
		]
	},

	# ============ VALUE (branch 3) ============
	{
		"id": "value_1", "branch": 3, "tier": 0,
		"name": "Chip Expert", "desc": "+10% chip value",
		"cost": 1, "max_level": 5,
		"pos": Vector2(450, -200),
		"parents": [],
		"mods": [{"stat": "chip_value", "flat": 0.0, "factor": 1.1}]
	},
	{
		"id": "value_2", "branch": 3, "tier": 1,
		"name": "XP Hoarder", "desc": "+15% XP gain",
		"cost": 2, "max_level": 4,
		"pos": Vector2(450, -100),
		"parents": ["value_1"],
		"mods": [{"stat": "xp_gain", "flat": 0.0, "factor": 1.15}]
	},
	{
		"id": "value_3", "branch": 3, "tier": 1,
		"name": "High Roller", "desc": "+20% chip value",
		"cost": 2, "max_level": 3,
		"pos": Vector2(550, -150),
		"parents": ["value_1"],
		"mods": [{"stat": "chip_value", "flat": 0.0, "factor": 1.2}]
	},
	{
		"id": "value_4", "branch": 3, "tier": 2,
		"name": "Compound Interest", "desc": "Chip value ×1.25, XP gain ×1.2",
		"cost": 3, "max_level": 2,
		"pos": Vector2(450, 0),
		"parents": ["value_2"],
		"mods": [
			{"stat": "chip_value", "flat": 0.0, "factor": 1.25},
			{"stat": "xp_gain", "flat": 0.0, "factor": 1.2}
		]
	},
	{
		"id": "value_5", "branch": 3, "tier": 2,
		"name": "Platinum Chips", "desc": "Chip value ×1.5",
		"cost": 3, "max_level": 2,
		"pos": Vector2(600, -50),
		"parents": ["value_3"],
		"mods": [{"stat": "chip_value", "flat": 0.0, "factor": 1.5}]
	},
	{
		"id": "value_6", "branch": 3, "tier": 3,
		"name": "Midas Touch", "desc": "Chip value ×2.0, XP gain ×1.5",
		"cost": 6, "max_level": 1,
		"pos": Vector2(450, 100),
		"parents": ["value_4", "value_5"],
		"mods": [
			{"stat": "chip_value", "flat": 0.0, "factor": 2.0},
			{"stat": "xp_gain", "flat": 0.0, "factor": 1.5}
		]
	},
	{
		"id": "value_7", "branch": 3, "tier": 3,
		"name": "Treasure Magnet", "desc": "+50% chip value, +30% XP gain",
		"cost": 5, "max_level": 1,
		"pos": Vector2(650, 50),
		"parents": ["value_5"],
		"mods": [
			{"stat": "chip_value", "flat": 0.0, "factor": 1.5},
			{"stat": "xp_gain", "flat": 0.0, "factor": 1.3}
		]
	},
	{
		"id": "value_8", "branch": 3, "tier": 0,
		"name": "Penny Pincher", "desc": "+5% chip value",
		"cost": 1, "max_level": 3,
		"pos": Vector2(350, -200),
		"parents": [],
		"mods": [{"stat": "chip_value", "flat": 0.0, "factor": 1.05}]
	},
	{
		"id": "value_9", "branch": 3, "tier": 1,
		"name": "Efficient Collector", "desc": "+10% XP gain",
		"cost": 2, "max_level": 2,
		"pos": Vector2(350, -100),
		"parents": ["value_8"],
		"mods": [{"stat": "xp_gain", "flat": 0.0, "factor": 1.1}]
	},
	{
		"id": "value_10", "branch": 3, "tier": 2,
		"name": "Value Proposition", "desc": "Chip value ×1.15, XP ×1.1",
		"cost": 3, "max_level": 2,
		"pos": Vector2(350, 0),
		"parents": ["value_9"],
		"mods": [
			{"stat": "chip_value", "flat": 0.0, "factor": 1.15},
			{"stat": "xp_gain", "flat": 0.0, "factor": 1.1}
		]
	},
	{
		"id": "value_11", "branch": 3, "tier": 3,
		"name": "Wealth Accumulator", "desc": "All value stats ×1.3",
		"cost": 6, "max_level": 1,
		"pos": Vector2(350, 100),
		"parents": ["value_6", "value_10"],
		"mods": [
			{"stat": "chip_value", "flat": 0.0, "factor": 1.3},
			{"stat": "xp_gain", "flat": 0.0, "factor": 1.3}
		]
	},
	{
		"id": "value_12", "branch": 3, "tier": 1,
		"name": "Skill Investor", "desc": "Levels grant +1 extra skill point",
		"cost": 3, "max_level": 1,
		"pos": Vector2(550, -200),
		"parents": ["value_1"],
		"mods": []
	},
	{
		"id": "value_13", "branch": 3, "tier": 2,
		"name": "Wisdom of Ages", "desc": "Levels grant +2 extra skill points",
		"cost": 5, "max_level": 1,
		"pos": Vector2(550, 0),
		"parents": ["value_12"],
		"mods": []
	},
	{
		"id": "value_14", "branch": 3, "tier": 3,
		"name": "Enlightenment", "desc": "XP required ×0.7, skill points per level +2",
		"cost": 8, "max_level": 1,
		"pos": Vector2(550, 150),
		"parents": ["value_11", "value_13"],
		"mods": []
	},
	{
		"id": "value_15", "branch": 3, "tier": 1,
		"name": "Chip Alchemist", "desc": "10% chance to double chip value on pickup",
		"cost": 2, "max_level": 2,
		"pos": Vector2(700, -150),
		"parents": [],
		"mods": []
	},
	{
		"id": "value_16", "branch": 3, "tier": 2,
		"name": "Transmutation", "desc": "25-value chips become 100-value 10% of the time",
		"cost": 4, "max_level": 1,
		"pos": Vector2(700, -50),
		"parents": ["value_15"],
		"mods": []
	},
	{
		"id": "value_17", "branch": 3, "tier": 3,
		"name": "Philosopher's Stone", "desc": "All value branch effects ×1.5",
		"cost": 10, "max_level": 1,
		"pos": Vector2(500, 200),
		"parents": ["value_11", "value_14"],
		"mods": [
			{"stat": "chip_value", "flat": 0.0, "factor": 1.5},
			{"stat": "xp_gain", "flat": 0.0, "factor": 1.5}
		]
	},
	{
		"id": "ability_2", "branch": 3, "tier": 0,
		"name": "Gold Rush", "desc": "ABILITY R — instantly vacuums nearby chips at 3× value. 20s recharge.",
		"cost": 12, "max_level": 1,
		"pos": Vector2(700, 200),
		"parents": ["value_1"],
		"ability": "gold_rush",
		"mods": []
	},

	# ============ SLOTS (branch 4) ============
	{
		"id": "slots_1", "branch": 4, "tier": 0,
		"name": "Reel Watcher", "desc": "+10% slot payout",
		"cost": 1, "max_level": 5,
		"pos": Vector2(150, -200),
		"parents": [],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 1.1}]
	},
	{
		"id": "slots_2", "branch": 4, "tier": 1,
		"name": "Cherry Picker", "desc": "CHERRY weight +50%, pays 2×",
		"cost": 2, "max_level": 3,
		"pos": Vector2(150, -100),
		"parents": ["slots_1"],
		"mods": []
	},
	{
		"id": "slots_3", "branch": 4, "tier": 1,
		"name": "Coin Sorter", "desc": "+15 inventory capacity",
		"cost": 2, "max_level": 5,
		"pos": Vector2(250, -150),
		"parents": ["slots_1"],
		"mods": [{"stat": "inventory_capacity", "flat": 15.0, "factor": 1.0}]
	},
	{
		"id": "slots_4", "branch": 4, "tier": 2,
		"name": "Jackpot Chaser", "desc": "Slot payout ×1.5, WILD 2× more common",
		"cost": 3, "max_level": 2,
		"pos": Vector2(150, 0),
		"parents": ["slots_2"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 1.5}]
	},
	{
		"id": "slots_5", "branch": 4, "tier": 2,
		"name": "Cabinet Polish", "desc": "Slot payout ×1.08",
		"cost": 3, "max_level": 3,
		"pos": Vector2(300, -50),
		"parents": ["slots_3"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 1.08}]
	},
	{
		"id": "slots_6", "branch": 4, "tier": 3,
		"name": "Megabucks", "desc": "Slot payout ×2.5, SEVEN 3× more common",
		"cost": 6, "max_level": 1,
		"pos": Vector2(150, 100),
		"parents": ["slots_4", "slots_5"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 2.5}]
	},
	{
		"id": "slots_7", "branch": 4, "tier": 3,
		"name": "One-Armed Bandit", "desc": "All wins ×2, but bet cost ×1.5",
		"cost": 6, "max_level": 1,
		"pos": Vector2(350, 50),
		"parents": ["slots_5"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 2.0}]
	},
	{
		"id": "slots_8", "branch": 4, "tier": 0,
		"name": "Lucky Coin", "desc": "+5% slot payout",
		"cost": 1, "max_level": 3,
		"pos": Vector2(50, -200),
		"parents": [],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 1.05}]
	},
	{
		"id": "slots_9", "branch": 4, "tier": 1,
		"name": "Token Feed", "desc": "+1 chip per click",
		"cost": 2, "max_level": 3,
		"pos": Vector2(50, -100),
		"parents": ["slots_8"],
		"mods": [{"stat": "pickup_capacity", "flat": 1.0, "factor": 1.0}]
	},
	{
		"id": "slots_10", "branch": 4, "tier": 2,
		"name": "Payline Master", "desc": "Pairs of any symbol pay 1× bet",
		"cost": 3, "max_level": 1,
		"pos": Vector2(50, 0),
		"parents": ["slots_9"],
		"mods": []
	},
	{
		"id": "slots_11", "branch": 4, "tier": 3,
		"name": "Slot God", "desc": "All slot effects ×1.5",
		"cost": 7, "max_level": 1,
		"pos": Vector2(50, 150),
		"parents": ["slots_6", "slots_10"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 1.5}]
	},
	{
		"id": "slots_12", "branch": 4, "tier": 1,
		"name": "Auto-Scoop", "desc": "Auto-grabs a nearby chip every 0.8 s",
		"cost": 3, "max_level": 4,
		"pos": Vector2(-50, -150),
		"parents": ["slots_1"],
		"mods": [{"stat": "auto_pickup", "flat": 0.25, "factor": 1.0}]
	},
	{
		"id": "slots_13", "branch": 4, "tier": 2,
		"name": "Servo Sweeper", "desc": "Auto-scoop ×3 rate, +1 chip per click",
		"cost": 5, "max_level": 1,
		"pos": Vector2(-50, -50),
		"parents": ["slots_12"],
		"mods": [
			{"stat": "auto_pickup", "flat": 0.5, "factor": 1.0},
			{"stat": "pickup_capacity", "flat": 1.0, "factor": 1.0}
		]
	},
	{
		"id": "slots_14", "branch": 4, "tier": 3,
		"name": "Infinite Jackpot", "desc": "Free spins chain, slot payout ×2",
		"cost": 8, "max_level": 1,
		"pos": Vector2(-50, 100),
		"parents": ["slots_13", "slots_7"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 2.0}]
	},
	{
		"id": "slots_15", "branch": 4, "tier": 1,
		"name": "Auto-Loader", "desc": "Auto-grabs a nearby chip every 1.2 s",
		"cost": 4, "max_level": 2,
		"pos": Vector2(250, -250),
		"parents": ["slots_1"],
		"mods": [{"stat": "auto_pickup", "flat": 0.18, "factor": 1.0}]
	},
	{
		"id": "slots_16", "branch": 4, "tier": 2,
		"name": "High Limit Room", "desc": "Slot payout ×1.4",
		"cost": 6, "max_level": 1,
		"pos": Vector2(250, 50),
		"parents": ["slots_15"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 1.4}]
	},
	{
		"id": "slots_17", "branch": 4, "tier": 3,
		"name": "Reel Reality", "desc": "All slots branch effects ×1.5",
		"cost": 10, "max_level": 1,
		"pos": Vector2(200, 200),
		"parents": ["slots_11", "slots_14"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 1.5}]
	},

	# ============ MAGNET (branch 5) ============
	{
		"id": "magnet_1", "branch": 5, "tier": 0,
		"name": "Field Coil", "desc": "UNLOCK THE MAGNET TOOL (30 SP). Switch to it with G; pulls up to 10 chips per pulse.",
		"cost": 30, "max_level": 1,
		"pos": Vector2(-50, -200),
		"parents": [],
		"mods": []
	},
	{
		"id": "magnet_2", "branch": 5, "tier": 1,
		"name": "Wider Field", "desc": "+2.0 m magnet radius",
		"cost": 2, "max_level": 5,
		"pos": Vector2(-50, -100),
		"parents": ["magnet_1"],
		"mods": [{"stat": "magnet_radius", "flat": 2.0, "factor": 1.0}]
	},
	{
		"id": "magnet_3", "branch": 5, "tier": 1,
		"name": "Extra Coils", "desc": "+4 chips per magnet pulse",
		"cost": 2, "max_level": 5,
		"pos": Vector2(50, -150),
		"parents": ["magnet_1"],
		"mods": [{"stat": "magnet_pull", "flat": 4.0, "factor": 1.0}]
	},
	{
		"id": "magnet_4", "branch": 5, "tier": 2,
		"name": "Deep Store", "desc": "+25 inventory capacity",
		"cost": 3, "max_level": 3,
		"pos": Vector2(-50, 0),
		"parents": ["magnet_3"],
		"mods": [{"stat": "inventory_capacity", "flat": 25.0, "factor": 1.0}]
	},
	{
		"id": "magnet_5", "branch": 5, "tier": 1,
		"name": "Quick Charge", "desc": "Ability recharge -12%",
		"cost": 2, "max_level": 3,
		"pos": Vector2(100, -50),
		"parents": ["magnet_1"],
		"mods": [{"stat": "ability_cooldown", "flat": 0.0, "factor": 0.88}]
	},
	{
		"id": "magnet_6", "branch": 5, "tier": 2,
		"name": "Tractor Beam", "desc": "Magnet radius ×1.4, ability recharge ×0.85",
		"cost": 4, "max_level": 2,
		"pos": Vector2(-50, 100),
		"parents": ["magnet_2", "magnet_5"],
		"mods": [
			{"stat": "magnet_radius", "flat": 0.0, "factor": 1.4},
			{"stat": "ability_cooldown", "flat": 0.0, "factor": 0.85}
		]
	},
	{
		"id": "magnet_7", "branch": 5, "tier": 3,
		"name": "Overpull", "desc": "+10 chips per magnet pulse",
		"cost": 5, "max_level": 3,
		"pos": Vector2(-50, 200),
		"parents": ["magnet_3", "magnet_6"],
		"mods": [{"stat": "magnet_pull", "flat": 10.0, "factor": 1.0}]
	},
	{
		"id": "magnet_8", "branch": 5, "tier": 0,
		"name": "Coin Sorter", "desc": "+10 inventory capacity",
		"cost": 1, "max_level": 4,
		"pos": Vector2(-150, -200),
		"parents": [],
		"mods": [{"stat": "inventory_capacity", "flat": 10.0, "factor": 1.0}]
	},
	{
		"id": "magnet_9", "branch": 5, "tier": 1,
		"name": "Fine Control", "desc": "+1.5 m magnet radius",
		"cost": 2, "max_level": 3,
		"pos": Vector2(-150, -100),
		"parents": ["magnet_8"],
		"mods": [{"stat": "magnet_radius", "flat": 1.5, "factor": 1.0}]
	},
	{
		"id": "magnet_10", "branch": 5, "tier": 2,
		"name": "Bulk Storage", "desc": "Inventory capacity ×1.5",
		"cost": 4, "max_level": 2,
		"pos": Vector2(-150, 0),
		"parents": ["magnet_4", "magnet_8"],
		"mods": [{"stat": "inventory_capacity", "flat": 0.0, "factor": 1.5}]
	},
	{
		"id": "magnet_11", "branch": 5, "tier": 2,
		"name": "Rapid Coils", "desc": "Ability recharge ×0.8",
		"cost": 3, "max_level": 2,
		"pos": Vector2(100, 0),
		"parents": ["magnet_5"],
		"mods": [{"stat": "ability_cooldown", "flat": 0.0, "factor": 0.8}]
	},
	{
		"id": "magnet_12", "branch": 5, "tier": 1,
		"name": "Servo Feed", "desc": "+2 chips per magnet pulse",
		"cost": 2, "max_level": 4,
		"pos": Vector2(50, 0),
		"parents": ["magnet_1"],
		"mods": [{"stat": "magnet_pull", "flat": 2.0, "factor": 1.0}]
	},
	{
		"id": "magnet_13", "branch": 5, "tier": 3,
		"name": "Gauss Barrel", "desc": "Radius ×1.3, +5 chips per pulse",
		"cost": 6, "max_level": 1,
		"pos": Vector2(100, 100),
		"parents": ["magnet_6", "magnet_9"],
		"mods": [
			{"stat": "magnet_radius", "flat": 0.0, "factor": 1.3},
			{"stat": "magnet_pull", "flat": 5.0, "factor": 1.0}
		]
	},
	{
		"id": "magnet_14", "branch": 5, "tier": 0,
		"name": "Pocket Field", "desc": "+3 chips per magnet pulse",
		"cost": 1, "max_level": 3,
		"pos": Vector2(50, -200),
		"parents": [],
		"mods": [{"stat": "magnet_pull", "flat": 3.0, "factor": 1.0}]
	},
	{
		"id": "magnet_15", "branch": 5, "tier": 3,
		"name": "Auto-Scoop Coil", "desc": "Auto-grabs a nearby chip every 0.8 s",
		"cost": 4, "max_level": 3,
		"pos": Vector2(150, 50),
		"parents": ["magnet_12"],
		"mods": [{"stat": "auto_pickup", "flat": 0.25, "factor": 1.0}]
	},
	{
		"id": "magnet_16", "branch": 5, "tier": 3,
		"name": "Magnetic Singularity", "desc": "All magnet stats ×1.5",
		"cost": 8, "max_level": 1,
		"pos": Vector2(0, 150),
		"parents": ["magnet_7", "magnet_13"],
		"mods": [
			{"stat": "magnet_radius", "flat": 0.0, "factor": 1.5},
			{"stat": "magnet_pull", "flat": 0.0, "factor": 1.5},
			{"stat": "ability_cooldown", "flat": 0.0, "factor": 0.9}
		]
	},
	{
		"id": "magnet_17", "branch": 5, "tier": 3,
		"name": "Endless Coil", "desc": "All magnet branch effects ×2.0",
		"cost": 10, "max_level": 1,
		"pos": Vector2(50, 250),
		"parents": ["magnet_16", "magnet_10", "magnet_15"],
		"mods": [
			{"stat": "magnet_radius", "flat": 0.0, "factor": 2.0},
			{"stat": "magnet_pull", "flat": 0.0, "factor": 2.0},
			{"stat": "inventory_capacity", "flat": 0.0, "factor": 1.5}
		]
	},
	{
		"id": "magnet_18", "branch": 5, "tier": 0,
		"name": "Coil Overdrive", "desc": "Magnet pulls +5 more chips per pulse (min 10 SP, requires Field Coil).",
		"cost": 10, "max_level": 1,
		"pos": Vector2(250, 250),
		"parents": ["magnet_1"],
		"mods": [{"stat": "magnet_pull", "flat": 5.0, "factor": 1.0}]
	},
	{
		"id": "ability_1", "branch": 5, "tier": 0,
		"name": "Pulse Nova", "desc": "ABILITY Q — shockwave pulls 4× magnet chips in double radius. 9s recharge.",
		"cost": 12, "max_level": 1,
		"pos": Vector2(250, 350),
		"parents": ["magnet_1"],
		"ability": "pulse_nova",
		"mods": []
	},
	{
		"id": "magnet_19", "branch": 5, "tier": 2,
		"name": "Wide Aperture", "desc": "Magnet pull ×1.5",
		"cost": 6, "max_level": 2,
		"pos": Vector2(0, 300),
		"parents": ["magnet_7"],
		"mods": [{"stat": "magnet_pull", "flat": 0.0, "factor": 1.5}]
	},

	# ============ PRESTIGE (branch 6) - unlocks after first prestige ============
	{
		"id": "prestige_1", "branch": 6, "tier": 0,
		"name": "Fresh Start", "desc": "Start with +5 skill points after prestige",
		"cost": 1, "max_level": 3,
		"pos": Vector2(-300, 400),
		"parents": [],
		"mods": [],
		"requires_prestige": 1
	},
	{
		"id": "prestige_2", "branch": 6, "tier": 1,
		"name": "Legacy Wealth", "desc": "Start with 100 chips after prestige",
		"cost": 2, "max_level": 3,
		"pos": Vector2(-300, 500),
		"parents": ["prestige_1"],
		"mods": [],
		"requires_prestige": 1
	},
	{
		"id": "prestige_3", "branch": 6, "tier": 1,
		"name": "Ancient Knowledge", "desc": "XP gain ×1.25 permanently",
		"cost": 3, "max_level": 2,
		"pos": Vector2(-200, 450),
		"parents": ["prestige_1"],
		"mods": [{"stat": "xp_gain", "flat": 0.0, "factor": 1.25}],
		"requires_prestige": 1
	},
	{
		"id": "prestige_4", "branch": 6, "tier": 2,
		"name": "Bloodline", "desc": "All stats ×1.1 per prestige level (stacks)",
		"cost": 5, "max_level": 5,
		"pos": Vector2(-300, 600),
		"parents": ["prestige_2", "prestige_3"],
		"mods": [],
		"requires_prestige": 2
	},
	{
		"id": "prestige_5", "branch": 6, "tier": 2,
		"name": "Inheritance", "desc": "Keep 10% of chips on prestige",
		"cost": 4, "max_level": 3,
		"pos": Vector2(-150, 550),
		"parents": ["prestige_3"],
		"mods": [],
		"requires_prestige": 2
	},
	{
		"id": "prestige_6", "branch": 6, "tier": 3,
		"name": "Dynasty", "desc": "Prestige markers grant +5% all stats each",
		"cost": 8, "max_level": 1,
		"pos": Vector2(-300, 700),
		"parents": ["prestige_4", "prestige_5"],
		"mods": [],
		"requires_prestige": 3
	},
	{
		"id": "prestige_7", "branch": 6, "tier": 3,
		"name": "Eternal Return", "desc": "Rebirth: reset everything for a permanent ×1.5 global multiplier",
		"cost": 15, "max_level": 1,
		"pos": Vector2(-100, 650),
		"parents": ["prestige_6"],
		"mods": [],
		"requires_prestige": 5
	},
	{
		"id": "prestige_8", "branch": 6, "tier": 0,
		"name": "Veteran's Insight", "desc": "See chip values before picking up",
		"cost": 1, "max_level": 1,
		"pos": Vector2(-400, 400),
		"parents": [],
		"mods": [],
		"requires_prestige": 1
	},
	{
		"id": "prestige_9", "branch": 6, "tier": 1,
		"name": "Foresight", "desc": "See next slot/roulette result (once per prestige)",
		"cost": 3, "max_level": 1,
		"pos": Vector2(-400, 500),
		"parents": ["prestige_8"],
		"mods": [],
		"requires_prestige": 2
	},
	{
		"id": "prestige_10", "branch": 6, "tier": 2,
		"name": "Time Walker", "desc": "Can undo one prestige (once)",
		"cost": 6, "max_level": 1,
		"pos": Vector2(-400, 600),
		"parents": ["prestige_9"],
		"mods": [],
		"requires_prestige": 3
	},
	{
		"id": "prestige_11", "branch": 6, "tier": 3,
		"name": "Paradox", "desc": "All prestige effects ×2.0",
		"cost": 12, "max_level": 1,
		"pos": Vector2(-400, 700),
		"parents": ["prestige_10", "prestige_6"],
		"mods": [],
		"requires_prestige": 4
	},
	{
		"id": "prestige_12", "branch": 6, "tier": 1,
		"name": "Ghost Chips", "desc": "Prestige chips give XP when collected",
		"cost": 2, "max_level": 1,
		"pos": Vector2(-200, 400),
		"parents": ["prestige_1"],
		"mods": [],
		"requires_prestige": 1
	},
	{
		"id": "prestige_13", "branch": 6, "tier": 2,
		"name": "Phantom Touch", "desc": "Collect chips through walls (short range)",
		"cost": 5, "max_level": 1,
		"pos": Vector2(-200, 650),
		"parents": ["prestige_12"],
		"mods": [],
		"requires_prestige": 2
	},
	{
		"id": "prestige_14", "branch": 6, "tier": 3,
		"name": "Phase Shift", "desc": "Walk through chip piles, no collision",
		"cost": 8, "max_level": 1,
		"pos": Vector2(-200, 750),
		"parents": ["prestige_13"],
		"mods": [],
		"requires_prestige": 3
	},
	{
		"id": "prestige_15", "branch": 6, "tier": 1,
		"name": "Legacy Slots", "desc": "Slot payout ×1.2 per prestige",
		"cost": 3, "max_level": 3,
		"pos": Vector2(0, 450),
		"parents": ["prestige_1"],
		"mods": [{"stat": "slot_payout", "flat": 0.0, "factor": 1.2}],
		"requires_prestige": 1
	},
	{
		"id": "prestige_16", "branch": 6, "tier": 2,
		"name": "Legacy Wheel", "desc": "Roulette luck +0.02 per prestige",
		"cost": 4, "max_level": 3,
		"pos": Vector2(0, 550),
		"parents": ["prestige_15"],
		"mods": [{"stat": "roulette_luck", "flat": 0.02, "factor": 1.0}],
		"requires_prestige": 2
	},
	{
		"id": "prestige_17", "branch": 6, "tier": 3,
		"name": "True High Roller", "desc": "All prestige branch effects ×2.0",
		"cost": 15, "max_level": 1,
		"pos": Vector2(-150, 800),
		"parents": ["prestige_7", "prestige_11", "prestige_16"],
		"mods": [],
		"requires_prestige": 5
	},
]

func get_all_nodes() -> Array[Dictionary]:
	return NODES.duplicate()

func get_node(id: String) -> Dictionary:
	for n in NODES:
		if n.id == id:
			return n
	return {}

func get_branch_nodes(branch: int) -> Array[Dictionary]:
	var out := []
	for n in NODES:
		if n.branch == branch:
			out.append(n)
	return out
