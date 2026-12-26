extends SceneTree

var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	main.save_path = "user://ssn989-native-smoke-test-%d.cfg" % OS.get_process_id()
	root.add_child(main)
	await process_frame
	main.victories = 0
	check(main.fleet["campaigns"].size() == 4, "archive loads four campaigns")
	var menu_buttons: Array[Node] = main.screen.find_children("*", "Button", false, false)
	if menu_buttons.size() != 2:
		check(false, "menu offers patrol and archive")
		quit(1)
		return
	for child in main.screen.get_children():
		if child is Label or child is Button:
			check(main.screen.get_rect().encloses(child.get_rect()), "menu fits the landscape viewport: " + child.text)
	check(not menu_buttons[0].get_rect().intersects(menu_buttons[1].get_rect()), "menu touch targets are separate")
	menu_buttons[1].pressed.emit()
	await process_frame
	var list := _find_archive(main.screen)
	check(list.size() == 16, "archive displays all 16 mission stages")
	main.show_menu()
	await process_frame
	main.screen.find_children("*", "Button", false, false)[0].pressed.emit()
	await process_frame
	var patrol = main.screen
	patrol.set_process(false)
	check(patrol.player != null and patrol.camera.current, "patrol creates a 3D world and camera")
	patrol.use_sonar()
	check(patrol.sonar_timer == 7.0 and patrol.sonar_cooldown == 9.0, "sonar starts and has cooldown")
	patrol.sonar_timer = 3.0
	patrol.use_sonar()
	check(patrol.sonar_timer == 3.0, "sonar cannot be reused during cooldown")
	patrol.use_silent()
	check(patrol.silent_timer == 6.0 and patrol.silent_cooldown == 18.0, "silent running starts")
	patrol.toggle_pause()
	var paused_elapsed: float = patrol.elapsed
	patrol._process(0.5)
	check(patrol.elapsed == paused_elapsed, "paused patrol does not advance")
	patrol.toggle_pause()
	patrol.charge_timer = 0.0
	patrol._process(0.01)
	check(patrol.charges.is_empty(), "silent running prevents new charges")
	patrol._spawn_enemy()
	var enemy: Node3D = patrol.enemies[0]["node"]
	patrol._update_enemies(0.0)
	check(patrol.enemies[0]["marker"].visible, "sonar reveals enemy label")
	enemy.position = Vector3(0, 0, -8)
	patrol.fire()
	check(patrol.torpedoes.size() == 1, "fire spawns a torpedo")
	patrol._update_torpedoes(0.1)
	check(patrol.enemies.is_empty() and patrol.score == 100, "torpedo sinks an enemy and scores")
	patrol._spawn_enemy()
	enemy = patrol.enemies[0]["node"]
	enemy.position = Vector3(9, 4, 20.0)
	patrol._update_enemies(0.1)
	check(patrol.convoy == 2, "enemy passing the player damages convoy")
	patrol._spawn_charge()
	patrol.charges[0].position = patrol.player.position
	patrol._update_charges(0.0)
	check(patrol.hull == 80, "charge damages player")
	patrol._damage_player(20)
	check(patrol.hull == 80, "invulnerability prevents repeated damage")
	var touch = patrol.touch
	var down := InputEventScreenTouch.new()
	down.index = 4
	down.pressed = true
	down.position = Vector2(100, 550)
	touch._input(down)
	var drag := InputEventScreenDrag.new()
	drag.index = 4
	drag.position = Vector2(164, 550)
	touch._input(drag)
	var fire_down := InputEventScreenTouch.new()
	fire_down.index = 5
	fire_down.pressed = true
	fire_down.position = touch._fire_center()
	touch._input(fire_down)
	check(touch.steering.x > 0.9 and touch.firing, "simultaneous steering and fire touches work")
	down.pressed = false
	touch._input(down)
	fire_down.pressed = false
	touch._input(fire_down)
	check(touch.steering == Vector2.ZERO and not touch.firing, "touch release stops movement and fire")
	patrol.elapsed = 54.99
	patrol._process(0.02)
	check(patrol.ended and main.victories == 1, "escort completes and records victory")
	await process_frame
	var saved := ConfigFile.new()
	check(saved.load(main.save_path) == OK and saved.get_value("escort", "victories") == 1, "victory persists in native save")
	main.start_patrol()
	await process_frame
	patrol = main.screen
	patrol.set_process(false)
	patrol.convoy = 0
	patrol._process(0.01)
	check(patrol.ended and main.victories == 1, "convoy loss ends the patrol without a victory")
	main.start_patrol()
	await process_frame
	patrol = main.screen
	patrol.set_process(false)
	patrol.rng.seed = 1234
	patrol.touch.firing = true
	patrol.invulnerable = 100.0
	for tick in range(3400):
		if patrol.ended:
			break
		patrol._process(1.0 / 60.0)
		check(patrol.enemies.size() <= patrol.ENEMY_LIMIT, "enemy count remains bounded")
		check(patrol.torpedoes.size() <= patrol.TORPEDO_LIMIT, "torpedo count remains bounded")
		check(patrol.charges.size() <= patrol.CHARGE_LIMIT, "depth charge count remains bounded")
		if patrol.ended:
			break
		if tick % 60 == 0:
			await process_frame
	check(patrol.ended and patrol.kills > 0, "held fire can finish a simulated patrol")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path)) == OK, "test save is removed")
	main.queue_free()
	await process_frame
	if failures == 0:
		print("Native 3D smoke tests passed")
	quit(1 if failures else 0)

func _find_archive(node: Node) -> Array:
	var results: Array = []
	if node is Label and "ARCHIVE ONLY" in node.text or node is Label and "PLAYABLE" in node.text:
		results.append(node)
	for child in node.get_children():
		results.append_array(_find_archive(child))
	return results
