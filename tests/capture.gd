extends Node
## Renders the real scene for a moment and saves screenshots, so the visual
## result can be inspected without opening the editor.

func _ready() -> void:
	GameState.delete_save()
	GameState.reset()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	# Grab the title card (with its credits line) before dismissing it.
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	_shot("shot_title.png")
	# The title card is a real modal; dismiss it so screenshots show the atrium.
	var title: Node = main.get_node_or_null("TitleScreen")
	if title != null and title.has_method("dismiss"):
		title.call("dismiss")
	await get_tree().create_timer(1.4).timeout
	await RenderingServer.frame_post_draw
	_shot("shot.png")

	# mouse-look diagnostic: feed synthetic motion and verify BOTH axes move the
	# head, which catches the "camera only turns one way" class of bug.
	var player_head: Node3D = (get_tree().get_first_node_in_group("player") as Node3D).get_node("Head")
	var look := func(rel: Vector2) -> Vector3:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var ev := InputEventMouseMotion.new()
		ev.relative = rel
		Input.parse_input_event(ev)
		await get_tree().process_frame
		return player_head.rotation
	var r0: Vector3 = player_head.rotation
	var r1: Vector3 = await look.call(Vector2(90.0, 0.0))
	var r2: Vector3 = await look.call(Vector2(0.0, 90.0))
	print("LOOK_DIAG yaw %.3f->%.3f (dyaw=%.3f) pitch %.3f->%.3f (dpitch=%.3f)" % [
		r0.y, r1.y, r1.y - r0.y, r1.x, r2.x, r2.x - r1.x])

	# close-up: stand in spawn pocket and look at an exposed coin stack
	var field: Node = main.get_node_or_null("Chips")
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if field != null and player != null and field._exposed_list.size() > 0:
		print("HERO_DIAG remaining=", GameState.remaining_chips, " exposed=", field._exposed_list.size())

		var target: Vector3 = field._slot_pos[field._exposed_list[0]]
		var best_d := INF
		var spawn_eye := Vector3(0.0, 19.67, 14.0)
		for s in field._exposed_list:
			var p: Vector3 = field._slot_pos[s]
			var d := p.distance_to(spawn_eye)
			if d > 1.5 and d < 4.5 and d < best_d:
				best_d = d
				target = p
		player.global_position = Vector3(0.0, 18.05, 14.0)
		var eye := player.global_position + Vector3(0.0, 1.62, 0.0)
		var dir := (target - eye).normalized()
		var head: Node3D = player.get_node("Head")
		head.rotation = Vector3(asin(dir.y), atan2(-dir.x, -dir.z), 0.0)
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_close.png")

		# click-only pickup: aim at that coin and verify remaining decreases & inventory increases
		var rem0 := GameState.remaining_chips
		var inv0 := GameState.inventory
		var grabbed: bool = field.try_click(player.get_node("Head/Camera"), 6.0)
		await get_tree().create_timer(0.7).timeout
		print("CLICK_DIAG grabbed=", grabbed, " rem=", rem0, "->", GameState.remaining_chips, " inv=", inv0, "->", GameState.inventory)

		# pickup capacity: one rank of Greedy Grip must add a second chip to the
		# very next click (it used to only raise the in-flight batch cap).
		Stats.add_modifier("pickup_capacity", 1.0, 1.0, "test_grip")
		var cap_eye := player.global_position + Vector3(0.0, 1.62, 0.0)
		var cap_target := Vector3.ZERO
		for s in field._exposed_list:
			var cp: Vector3 = field._slot_pos[s]
			if cp.distance_to(cap_eye) > 1.2 and cp.distance_to(cap_eye) < 4.0:
				cap_target = cp
				break
		if cap_target != Vector3.ZERO:
			var cap_dir := (cap_target - cap_eye).normalized()
			player.get_node("Head").rotation = Vector3(asin(cap_dir.y), atan2(-cap_dir.x, -cap_dir.z), 0.0)
			await get_tree().create_timer(0.25).timeout
		var cap0 := GameState.inventory
		var cap_ok: bool = field.try_click(player.get_node("Head/Camera"), 6.0)
		await get_tree().create_timer(0.8).timeout
		print("CAPACITY_DIAG ok=%s grabbed=%d capacity=%.0f (expect 2)" % [
			str(cap_ok), GameState.inventory - cap0, Stats.get_stat("pickup_capacity")])
		Stats.remove_source("test_grip")

		# magnet tool: locked until the Field Coil unlock is bought; once owned
		# it is a tool you switch to with G, then left click / F pulls chips.
		var inv_m0 := GameState.inventory
		var locked_ok: bool = not field.activate_magnet()
		GameState.set_magnet_unlocked(true)
		await get_tree().create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_magnet_tool.png")
		# switch to the magnet tool and verify the switch + the pull
		var tool_after_toggle: String = GameState.toggle_tool()
		field.activate_magnet()
		await get_tree().create_timer(0.5).timeout
		print("MAGNET_DIAG inv=", inv_m0, "->", GameState.inventory, " locked=%s tool=%s pull=%.0f hand=%.0f flying=%d cd=%.2f" % [
			str(locked_ok), tool_after_toggle, Stats.get_stat("magnet_pull"), Stats.get_stat("hand_pull"),
			field._flying.size(), GameState.ability_cooldown_left("pulse_nova")])

		# abilities: skill-gated, and the only pickup actions with a recharge
		GameState.inventory = 0
		GameState.inventory_changed.emit(GameState.inventory, GameState.max_inventory())
		GameState.unlock_ability("pulse_nova")
		var inv_n0 := GameState.inventory
		var nova_ok: bool = field.pulse_nova()
		GameState.start_ability_cooldown("pulse_nova")
		await get_tree().create_timer(0.3).timeout
		print("NOVA_DIAG ok=%s inv=%d->%d cd=%.1f ready=%s" % [
			str(nova_ok), inv_n0, GameState.inventory,
			GameState.ability_cooldown_left("pulse_nova"),
			str(GameState.ability_ready("pulse_nova"))])

		GameState.inventory = 0
		GameState.inventory_changed.emit(GameState.inventory, GameState.max_inventory())
		GameState.unlock_ability("gold_rush")
		var inv_g0 := GameState.inventory
		var gold_ok: bool = field.gold_rush()
		await get_tree().create_timer(0.2).timeout
		print("GOLD_DIAG ok=%s inv=%d->%d chips=%.0f" % [
			str(gold_ok), inv_g0, GameState.inventory, GameState.chips])

		# god-mode stress: the worst-case magnet click used to freeze because
		# collision + exposed-list rebuilds ran once per chip. It must now stay
		# well under a frame or two.
		Stats.add_modifier("magnet_pull", 50.0, 2.0, "admin_god_test")
		Stats.add_modifier("hand_pull", 10.0, 2.0, "admin_god_hand")
		GameState.inventory = 0
		GameState.inventory_changed.emit(GameState.inventory, GameState.max_inventory())
		var god_t0 := Time.get_ticks_msec()
		field.activate_magnet()
		var god_ms := Time.get_ticks_msec() - god_t0
		print("GOD_DIAG magnet_ms=%d pull=%.0f hand=%.0f" % [
			god_ms, Stats.get_stat("magnet_pull"), Stats.get_stat("hand_pull")])
		Stats.remove_source("admin_god_test")
		Stats.remove_source("admin_god_hand")

		# close-up of the rebuilt cash-exchange dispenser on the spawn pad
		_place_player(player, Vector3(-0.8, 18.45, 14.0), Vector3(2.6, 19.0, 14.0))
		await get_tree().create_timer(0.45).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_exchange.png")

		# floor-click diagnostic: aim straight down at the bare concrete strip
		# beside the chip grid; it must NOT grab a chip from a nearby stack.
		player.global_position = Vector3(19.6, 18.3, 0.0)
		player.set("velocity", Vector3.ZERO)
		var fhead: Node3D = player.get_node("Head")
		fhead.rotation = Vector3(-1.30, 0.0, 0.0)
		await get_tree().create_timer(0.2).timeout
		var rem_floor := GameState.remaining_chips
		var grabbed_floor: bool = field.try_click(player.get_node("Head/Camera"), 6.0)
		print("FLOOR_DIAG grabbed_on_bare_slab=%s rem_unchanged=%s" % [
			str(grabbed_floor), str(GameState.remaining_chips == rem_floor)])

	# traversal diagnostic: drop onto the pile from above, then try to walk out
	for pt: Vector3 in [Vector3(1.0, 25.0, 14.0), Vector3(0.0, 26.0, 8.0), Vector3(5.0, 26.0, -5.0)]:
		player.global_position = pt
		player.set("velocity", Vector3.ZERO)
		await get_tree().create_timer(1.3).timeout
		print("DROP_DIAG from=(%.1f,%.1f,%.1f) rest=(%.2f,%.3f,%.2f) on_floor=%s" % [
			pt.x, pt.y, pt.z,
			player.global_position.x, player.global_position.y, player.global_position.z,
			str(player.is_on_floor())])
	player.global_position = Vector3(1.0, 18.4, 16.5)
	player.set("velocity", Vector3.ZERO)
	player.set("_yaw", -PI * 0.5)
	player.call("_apply_look")
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await get_tree().create_timer(2.4).timeout
	Input.action_release("sprint")
	Input.action_release("move_forward")
	print("WALK_DIAG pos=(%.2f, %.2f, %.2f) on_floor=%s" % [
		player.global_position.x, player.global_position.y, player.global_position.z,
		str(player.is_on_floor())])
	var px: float = player.global_position.x
	var pz: float = player.global_position.z
	var qg := PhysicsRayQueryParameters3D.create(Vector3(px, 40.0, pz), Vector3(px, -1.0, pz))
	qg.collision_mask = 1
	var ghit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(qg)
	print("WALK_GROUND at=(%.2f,%.2f) ground=%.3f" % [px, pz, (ghit["position"] as Vector3).y if not ghit.is_empty() else -1.0])

	# collision probe: how high is the chip surface at a few points?
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for zz: float in [14.0, 17.0, 18.5, 20.0, 25.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(1.0, 30.0, zz), Vector3(1.0, -1.0, zz))
		q.collision_mask = 1
		var hit: Dictionary = space.intersect_ray(q)
		var hy: float = -1.0
		var meta: String = ""
		if not hit.is_empty():
			hy = (hit["position"] as Vector3).y
			var col: Object = hit.get("collider")
			if col != null and col.has_meta("machine"):
				meta = str(col.get_meta("machine"))
		print("SURFACE_DIAG z=%.1f y=%.2f meta=%s" % [zz, hy, meta])

	# cash exchange diagnostic: timed disposal must grant nothing
	GameState.inventory = 40
	GameState.inventory_changed.emit(GameState.inventory, GameState.max_inventory())
	var sp_before_ex := GameState.skill_points
	var inv_before_ex := GameState.inventory
	var dump_t0 := Time.get_ticks_msec()
	Tables.interact("exchange")
	await get_tree().create_timer(0.24).timeout
	await RenderingServer.frame_post_draw
	_shot("shot_dump.png")
	while GameState.dumping and Time.get_ticks_msec() - dump_t0 < 5000:
		await get_tree().process_frame
	var dump_secs := (Time.get_ticks_msec() - dump_t0) / 1000.0
	print("EXCHANGE_DIAG inv=", inv_before_ex, "->", GameState.inventory, " took=%.2fs sp_unchanged=%s" % [dump_secs, str(GameState.skill_points == sp_before_ex)])

	# table diagnostic: fund skill points, spin both games, report SP
	GameState.grant_skill_points(100)
	var atrium: Node = main.get_node_or_null("Atrium")
	var slot_uid: int = -1
	var wheel_uid: int = -1
	if atrium != null:
		if (atrium._slot_label_uids as Array).size() > 0:
			slot_uid = int(atrium._slot_label_uids[0])
		if (atrium._roulette_uids as Array).size() > 0:
			wheel_uid = int(atrium._roulette_uids[0])

	# No exposed chip may sit inside a machine volume in the start bowl — those
	# are the ones you can see but never pick up.
	var stuck := 0
	var checked_zones := 0
	for z_var in atrium.machine_zones():
		var zone: Dictionary = z_var
		var zp: Vector3 = zone["pos"]
		var zh: Vector2 = zone["half"]
		if absf(zp.y - field.top_floor_y) > 1.0:
			continue
		if Vector2(zp.x, zp.z).distance_to(field.SPAWN_POS) > field.SPAWN_SLOPE_R:
			continue
		var zkind := str(zone.get("kind", ""))
		if zkind != "slot" and zkind != "exchange":
			continue
		checked_zones += 1
		var ztop: float = zp.y + float(zone["height"])
		for s in field._exposed_list:
			var sp: Vector3 = field._slot_pos[s]
			if absf(sp.x - zp.x) <= zh.x and absf(sp.z - zp.z) <= zh.y and sp.y >= zp.y + 0.05 and sp.y <= ztop:
				stuck += 1
	print("STUCK_DIAG exposed_inside_machines=%d bowl_zones=%d zones=%d exposed=%d" % [
		stuck, checked_zones, atrium.machine_zones().size(), field._exposed_list.size()])
	var sp0 := GameState.skill_points
	Tables.interact("slot", slot_uid)
	var sp1 := GameState.skill_points
	Tables.interact("roulette", wheel_uid)
	var sp2 := GameState.skill_points
	GameState.raise_bet()
	print("TABLE_DIAG sp_start=%d after_slot=%d after_roulette=%d bet=%d slotUid=%d wheelUid=%d" % [sp0, sp1, sp2, GameState.bet, slot_uid, wheel_uid])

	# 3D table animation diagnostic: exactly ONE cabinet may animate per spin
	if atrium != null:
		await get_tree().create_timer(0.35).timeout
		var changed: int = 0
		for lbl in atrium._slot_labels:
			if lbl.text != "·   ·   ·":
				changed += 1
		var rotating: int = 0
		for wheel in atrium._roulette_wheels:
			if absf((wheel as Node3D).rotation.y) > 0.01:
				rotating += 1
		print("ANIM_DIAG slotLabels=%d wheelNodes=%d slotSpin=%s wheelSpin=%s spinningCards=%d spinningWheels=%d" % [
			atrium._slot_labels.size(), atrium._roulette_wheels.size(),
			str(atrium._slot_spinning), str(atrium._roulette_spinning), changed, rotating])
		await get_tree().create_timer(2.4).timeout
		var result_labels: int = 0
		for lbl in atrium._slot_labels:
			if lbl.text != "·   ·   ·":
				result_labels += 1
		var settled: int = 0
		for wheel in atrium._roulette_wheels:
			if absf((wheel as Node3D).rotation.y) > 0.01:
				settled += 1
		print("ANIM_DONE slotSpin=%s wheelSpin=%s resultLabels=%d rotatedWheels=%d" % [
			str(atrium._slot_spinning), str(atrium._roulette_spinning), result_labels, settled])

	# table audio: every slot/roulette effect must exist in the procedural bank
	var table_sounds := ["slot_lever", "slot_tick", "reel_stop", "slot_win", "jackpot", "roulette_spin", "ball_drop"]
	var missing_sounds: Array[String] = []
	for id in table_sounds:
		if not Sfx._streams.has(id):
			missing_sounds.append(id)
	print("SOUND_DIAG streams=%d voices=%d missing=%s" % [
		Sfx._streams.size(), Sfx._players.size(), str(missing_sounds)])

	# fixed views of the tables and slot row
	_place_player(player, Vector3(-6.0, 0.05, 16.0), Vector3(-13.0, 1.0, 13.0))
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	_shot("shot_roulette.png")

	_place_player(player, Vector3(0.0, 18.05, 12.6), Vector3(0.0, 20.0, 18.6))
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	_shot("shot_slots.png")

	# E-prompt diagnostic: stand at the slot cabinets and see what the reticle hits
	_place_player(player, Vector3(0.0, 0.05, -16.6), Vector3(0.0, 1.6, -18.9))
	await get_tree().create_timer(0.2).timeout
	print("INTERACT_DIAG ", player.peek_interact())

	# upper ring: chips on the slab, void in the middle
	_place_player(player, Vector3(0.0, 6.05, 14.0), Vector3(0.0, 6.6, -2.0))
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	_shot("shot_floor1.png")

	# the stair switchback from the ground
	_place_player(player, Vector3(0.0, 0.05, 2.0), Vector3(0.0, 3.4, -6.6))
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	_shot("shot_stairs.png")

	# perf probe: average FPS over one second at the opening view. Vsync is
	# disabled so the number reports render capacity instead of the panel
	# refresh cap (otherwise a 75 Hz monitor always reads ~75).
	_place_player(player, Vector3(0.0, 0.05, 14.0), Vector3(0.0, 0.9, 0.0))
	var vsync_before: int = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().create_timer(0.5).timeout
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while Time.get_ticks_msec() - t0 < 1200:
		await get_tree().process_frame
		frames += 1
	var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
	print("PERF fps=%.1f frames=%d over=%.2fs" % [frames / elapsed, frames, elapsed])

	# isolate the viewmodel cost: same view, tool hidden
	var was_unlocked: bool = GameState.magnet_unlocked
	GameState.set_magnet_unlocked(false)
	await get_tree().create_timer(0.3).timeout
	var t1 := Time.get_ticks_msec()
	var frames1 := 0
	while Time.get_ticks_msec() - t1 < 1200:
		await get_tree().process_frame
		frames1 += 1
	var elapsed1 := (Time.get_ticks_msec() - t1) / 1000.0
	print("PERF_NOTOOL fps=%.1f frames=%d over=%.2fs" % [frames1 / elapsed1, frames1, elapsed1])
	GameState.set_magnet_unlocked(was_unlocked)
	DisplayServer.window_set_vsync_mode(vsync_before as DisplayServer.VSyncMode)

	# skill tree: open, hover a node, purchase it, verify stats really change
	var tree: Node = main.get_node_or_null("SkillTree")
	if tree != null:
		GameState.grant_skill_points(70)
		var reach_before: float = Stats.get_stat("collect_reach")
		tree._open()
		await get_tree().create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_tree.png")
		var tpos: Vector2 = tree._pos.get("reach_1", Vector2(640.0, 320.0))
		tree._mouse = tpos
		tree._update_hover(tpos)
		tree._root.queue_redraw()
		await get_tree().create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_tree_hover.png")
		var lvl0: int = GameState.get_node_level("reach_1")
		tree._try_purchase(tree._data.get_node("reach_1"))
		var lvl1: int = GameState.get_node_level("reach_1")
		tree._try_purchase(tree._data.get_node("reach_1"))
		var lvl2: int = GameState.get_node_level("reach_1")
		var reach_after: float = Stats.get_stat("collect_reach")
		# tool node: magnet upgrades must move real stats and cost more per level
		var mr0: float = Stats.get_stat("magnet_radius")
		var mp0: float = Stats.get_stat("magnet_pull")
		tree._try_purchase(tree._data.get_node("magnet_1"))
		tree._try_purchase(tree._data.get_node("magnet_2"))
		tree._try_purchase(tree._data.get_node("magnet_2"))
		tree._try_purchase(tree._data.get_node("magnet_3"))
		var mr1: float = Stats.get_stat("magnet_radius")
		var mp1: float = Stats.get_stat("magnet_pull")
		print("TOOL_DIAG unlocked=%s magnetRadius=%.2f->%.2f magnetPull=%.1f->%.1f cost3=%d cost4=%d" % [
			str(GameState.magnet_unlocked), mr0, mr1, mp0, mp1,
			tree._data.node_cost(tree._data.get_node("magnet_2"), 2),
			tree._data.node_cost(tree._data.get_node("magnet_2"), 3)])
		# hand ability: Two-Handed Grab raises hand_pull 1 -> 2 (cost 10 SP)
		var hp0: float = Stats.get_stat("hand_pull")
		tree._try_purchase(tree._data.get_node("hand_1"))
		var hp1: float = Stats.get_stat("hand_pull")
		print("HAND_DIAG hand_pull=%.1f->%.1f cost10=%d" % [hp0, hp1, tree._data.node_cost(tree._data.get_node("hand_1"), 0)])
		# ability nodes: buying them unlocks the Q/R skills
		GameState.clear_abilities()
		var nova0: bool = GameState.has_ability("pulse_nova")
		tree._try_purchase(tree._data.get_node("ability_1"))
		var nova1: bool = GameState.has_ability("pulse_nova")
		tree._try_purchase(tree._data.get_node("value_1"))
		tree._try_purchase(tree._data.get_node("ability_2"))
		var gold1: bool = GameState.has_ability("gold_rush")
		print("ABILITY_DIAG nova=%s->%s gold=%s cdStat=%.2f novaCost=%d goldCost=%d" % [
			str(nova0), str(nova1), str(gold1), Stats.get_stat("ability_cooldown"),
			tree._data.node_cost(tree._data.get_node("ability_1"), 0),
			tree._data.node_cost(tree._data.get_node("ability_2"), 0)])
		# a node with no explicit modifiers must still grant something
		GameState.prestige_marks = 1
		var xp0: float = Stats.get_stat("xp_gain")
		tree._try_purchase(tree._data.get_node("prestige_1"))
		var xp1: float = Stats.get_stat("xp_gain")
		print("TREE_DIAG level=%d->%d->%d reach=%.2f->%.2f nodes=%d sp=%d fallbackXP=%.3f->%.3f prestigeLvl=%d" % [lvl0, lvl1, lvl2, reach_before, reach_after, tree._pos.size(), GameState.skill_points, xp0, xp1, GameState.get_node_level("prestige_1")])
		await get_tree().create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_tree_bought.png")
		tree._close()

	# prestige: level gate, run reset, prestige nodes survive
	GameState.level = 20
	GameState.skill_points = 40
	GameState.set_node_level("reach_2", 1)
	GameState.set_node_level("prestige_1", 1)
	var marks0: int = GameState.prestige_marks
	var prestige_ok: bool = GameState.prestige()
	print("PRESTIGE_DIAG ok=%s marks=%d->%d lvl=%d sp=%d keptPrestige=%d clearedReach=%d" % [
		str(prestige_ok), marks0, GameState.prestige_marks, GameState.level,
		GameState.skill_points, GameState.get_node_level("prestige_1"),
		GameState.get_node_level("reach_2")])

	# versioned save round-trip (including the picked-chip field state)
	GameState.level = 7
	GameState.skill_points = 9
	GameState.chips = 1234.0
	GameState.set_node_level("reach_1", 2)
	var field_rem0: int = 0
	if field != null:
		field_rem0 = int(field._total_remaining)
	var save_ok: bool = GameState.save_game()
	GameState.level = 1
	GameState.skill_points = 0
	GameState.chips = 0.0
	GameState.clear_node_levels()
	var load_ok: bool = GameState.load_game()
	var field_rem1: int = 0
	if field != null:
		field_rem1 = int(field._total_remaining)
	print("SAVE_DIAG saved=%s loaded=%s version=%d lvl=%d sp=%d chips=%.0f reach1=%d field=%d->%d" % [
		str(save_ok), str(load_ok), GameState.SAVE_VERSION, GameState.level,
		GameState.skill_points, GameState.chips, GameState.get_node_level("reach_1"),
		field_rem0, field_rem1])

	# verify the F1 dev panel layout
	var dev := main.get_node_or_null("DevPanel")
	if dev != null:
		dev._toggle()
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_panel.png")
		dev._toggle()

	# verify the F2 admin panel layout
	var admin := main.get_node_or_null("AdminPanel")
	if admin != null:
		admin._toggle()
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_admin.png")
		admin._toggle()

	# HUD help: H reveals the two discreet tooltip cards, H again hides them
	var hud: Node = main.get_node_or_null("HUD")
	if hud != null:
		hud._input(_key_event(KEY_H))
		await get_tree().create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_help.png")
		var shown: int = 0
		for card in hud._help_cards:
			if (card as Control).visible:
				shown += 1
		hud._input(_key_event(KEY_H))
		var hidden: int = 0
		for card in hud._help_cards:
			if not (card as Control).visible:
				hidden += 1
		print("HELP_DIAG cards=%d shown=%d hidden_after_toggle=%d" % [
			hud._help_cards.size(), shown, hidden])

	# verify the ESC pause menu opens, pauses, and releases cleanly
	var pause := main.get_node_or_null("PauseMenu")
	if pause != null:
		pause._open()
		await get_tree().create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		_shot("shot_pause.png")
		var paused_ok: bool = get_tree().paused
		pause._close()
		print("PAUSE_DIAG opened_paused=%s closed_running=%s" % [
			str(paused_ok), str(not get_tree().paused)])

	# never leave a capture-run save behind for the next real launch
	GameState.delete_save()
	get_tree().quit()


func _place_player(player: Node3D, pos: Vector3, look_at: Vector3) -> void:
	player.global_position = pos
	var eye := pos + Vector3(0.0, 1.62, 0.0)
	var dir := (look_at - eye).normalized()
	var head: Node3D = player.get_node("Head")
	head.rotation = Vector3(asin(dir.y), atan2(-dir.x, -dir.z), 0.0)


func _key_event(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	return ev


func _shot(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://_captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name))
	print("CAPTURE_OK ", dir.path_join(name))
