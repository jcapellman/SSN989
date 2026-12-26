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
	if menu_buttons.size() != 3:
		check(false, "menu offers patrol, archive and settings")
		quit(1)
		return
	for child in main.screen.get_children():
		if child is Label or child is Button:
			check(main.screen.get_rect().encloses(child.get_rect()), "menu fits the landscape viewport: " + child.text)
	check(not menu_buttons[0].get_rect().intersects(menu_buttons[1].get_rect()), "menu touch targets are separate")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = menu_buttons[1].get_rect().get_center()
	click.global_position = click.position
	var motion := InputEventMouseMotion.new()
	motion.position = click.position
	motion.global_position = click.position
	root.push_input(motion, true)
	await process_frame
	click.pressed = true
	click.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(click, true)
	await process_frame
	click = click.duplicate()
	click.pressed = false
	click.button_mask = 0
	root.push_input(click, true)
	await process_frame
	if main.screen.find_children("*", "ScrollContainer", true, false).is_empty():
		check(false, "archive button opens archive on pointer click")
		quit(1)
		return
	var scroll_probe: ScrollContainer = main.screen.find_children("*", "ScrollContainer", true, false)[0]
	check(scroll_probe.size.y > 200 and main.screen.get_global_rect().encloses(scroll_probe.get_global_rect()), "archive list is visible within the screen")
	var wheel := InputEventMouseButton.new()
	wheel.position = Vector2(1100, 620)
	wheel.global_position = wheel.position
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel, true)
	wheel = wheel.duplicate()
	wheel.pressed = false
	root.push_input(wheel, true)
	await process_frame
	check(scroll_probe.scroll_vertical > 0, "archive list responds to scroll input")
	scroll_probe.scroll_vertical = 0
	await process_frame
	for campaign_index in range(4):
		var list := _find_archive(main.screen)
		check(list.size() == 4, "archive displays four stages in each era")
		check(not main.screen.find_children("*", "ScrollContainer", true, false).is_empty(), "archive has a scrollable fleet list")
		var model_buttons: Array[Node] = main.screen.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "VIEW 3D MODEL")
		check(not model_buttons.is_empty(), "each campaign offers 3D vessel previews")
		if not model_buttons.is_empty():
			check(main.screen.get_global_rect().encloses(model_buttons[0].get_global_rect()), "first model button is visible")
			await _click_button(model_buttons[0])
			check(main.screen.find_children("*", "SubViewport", true, false).size() == 1, "vessel preview opens a 3D viewport")
			check(main.screen.find_children("*", "MeshInstance3D", true, false).size() >= 5, "vessel preview contains a constructed 3D model")
			await _click_button(main.screen.find_children("*", "Button", true, false)[0])
		if campaign_index < 3:
			var tabs: Array[Node] = main.screen.find_children("*", "Button", true, false)
			check(main.screen.get_global_rect().encloses(tabs[campaign_index + 2].get_global_rect()), "era tab is visible")
			await _click_button(tabs[campaign_index + 2])
	var models = load("res://scripts/models.gd")
	var explosion_image: Image = load("res://art/explosion.svg").get_image()
	if explosion_image.is_compressed():
		explosion_image.decompress()
	for frame in range(8):
		var visible_pixels := 0
		for x in range(frame * 256, (frame + 1) * 256, 8):
			for y in range(0, 256, 8):
				if explosion_image.get_pixel(x, y).a > 0.02:
					visible_pixels += 1
		check(visible_pixels > 20, "explosion sprite frame contains visible artwork")
	for campaign in main.fleet["campaigns"]:
		for stage in campaign["fleet"]:
			for role in ["player", "enemy", "boss"]:
				if stage.has(role):
					var name: String = stage[role]["name"]
					var boat: Node3D = models.submarine(main.fleet["profiles"][name], role != "player", name)
					check(boat.get_child_count() >= 5 and boat.get_child_count() <= 18, "detailed model has bounded draw calls for " + name)
					var vertices := 0
					for piece: MeshInstance3D in boat.get_children():
						vertices += piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
					check(vertices > 4000, "model contains detailed geometry for " + name)
					check(boat.get_child(0).mesh is ArrayMesh, "hull is a class-shaped mesh for " + name)
					var hull_arrays: Array = boat.get_child(1).mesh.surface_get_arrays(0)
					var vertex: Vector3 = hull_arrays[Mesh.ARRAY_VERTEX][0]
					var normal: Vector3 = hull_arrays[Mesh.ARRAY_NORMAL][0]
					check(Vector3(vertex.x, vertex.y, 0).dot(normal) > 0, "hull normals face outward for " + name)
					boat.free()
	var sargo: Node3D = models.submarine(main.fleet["profiles"]["SARGO CLASS"], false, "SARGO CLASS")
	var tench: Node3D = models.submarine(main.fleet["profiles"]["TENCH CLASS"], false, "TENCH CLASS")
	check(sargo.get_child(4).mesh.get_aabb() != tench.get_child(4).mesh.get_aabb(), "WWII fittings vary")
	sargo.free()
	tench.free()
	var old_boat: Node3D = models.submarine(main.fleet["profiles"]["TYPE VIIB"], true, "TYPE VIIB")
	var future_boat: Node3D = models.submarine(main.fleet["profiles"]["SSN 989 ABYSSAL"], false, "SSN 989 ABYSSAL")
	check(old_boat.get_child(1).mesh.get_aabb().size.x * 1.5 < future_boat.get_child(1).mesh.get_aabb().size.x, "future hull has a visibly wider silhouette than a U-boat")
	old_boat.free()
	future_boat.free()
	main.show_menu()
	await process_frame
	main.screen.find_children("*", "Button", false, false)[2].pressed.emit()
	await process_frame
	var sliders: Array[Node] = main.screen.find_children("*", "HSlider", true, false)
	var switches: Array[Node] = main.screen.find_children("*", "CheckButton", true, false)
	check(sliders.size() == 2 and switches.size() == 1, "settings expose audio and haptic controls")
	if sliders.size() == 2 and switches.size() == 1:
		sliders[0].value = 0.25
		sliders[1].value = 0.0
		switches[0].button_pressed = false
		check(is_equal_approx(main.audio.music.volume_db, linear_to_db(0.25)) and main.audio.effect_level == 0.0, "sliders adjust active audio levels")
		var settings := ConfigFile.new()
		check(settings.load(main.save_path) == OK and is_equal_approx(settings.get_value("settings", "music"), 0.25) and settings.get_value("settings", "effects") == 0.0 and settings.get_value("settings", "haptics") == false, "settings persist")
		main.music_level = 1.0
		main.effects_level = 1.0
		main.haptics = true
		main._load_progress()
		check(is_equal_approx(main.music_level, 0.25) and main.effects_level == 0.0 and not main.haptics, "settings load from save")
	main.show_menu()
	await process_frame
	main.screen.find_children("*", "Button", false, false)[0].pressed.emit()
	await process_frame
	var patrol = main.screen
	patrol.set_process(false)
	check(patrol.player != null and patrol.camera.current, "patrol creates a 3D world and camera")
	check(patrol.camera.projection == Camera3D.PROJECTION_ORTHOGONAL and patrol.camera.position.z > 0, "camera shows a side-on view")
	check(patrol.player.position.x < 0 and is_zero_approx(patrol.player.position.z), "player starts on the left gameplay plane")
	var rock_x: float = patrol.seabed[0].position.x
	var start_position: Vector3 = patrol.player.position
	patrol.touch.steering = Vector2(1, -1)
	patrol._process(0.1)
	check(patrol.player.position.x > start_position.x and patrol.player.position.y > start_position.y and patrol.player.position.z == 0, "steering moves right and up in the side view")
	patrol.touch.steering = Vector2.ZERO
	check(patrol.seabed[0].position.x != rock_x, "seabed scrolls during patrol")
	patrol.fire()
	var shot_start: Vector3 = patrol.torpedoes[0]["node"].position
	patrol._update_torpedoes(0.1)
	check(patrol.torpedoes[0]["node"].position.x > shot_start.x, "untargeted torpedo travels right")
	patrol.torpedoes[0]["node"].queue_free()
	patrol.torpedoes.clear()
	patrol.fire_timer = 0.0
	var sonar_channel: int = main.audio.next_effect
	patrol.use_sonar()
	check(patrol.sonar_timer == 7.0 and patrol.sonar_cooldown == 9.0, "sonar starts and has cooldown")
	check(main.audio.effects[sonar_channel].stream == main.audio.sounds["sonar"], "sonar triggers a sound effect")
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
	check(enemy.position.x == patrol.ENEMY_SPAWN_X and enemy.position.z == 0, "enemies enter from the right on the gameplay plane")
	patrol._update_enemies(0.0)
	check(patrol.enemies[0]["marker"].visible, "sonar reveals enemy label")
	enemy.position = patrol.player.position + Vector3(8, 0, 0)
	patrol.fire()
	check(patrol.torpedoes.size() == 1 and patrol.torpedoes[0]["target"] == enemy, "fire targets an enemy to the right")
	patrol._update_torpedoes(0.1)
	check(patrol.enemies.is_empty() and patrol.score == 100, "torpedo sinks an enemy and scores")
	check(patrol.explosions.size() == 1 and patrol.explosions[0]["node"].get_child(0) is Sprite3D, "sinking an enemy creates a sprite explosion")
	check(patrol.debris.size() > 4, "sinking a boat breaks its hull and fittings into actual mesh debris")
	var debris_start: Vector3 = patrol.debris[0]["node"].position
	patrol.toggle_pause()
	patrol._process(0.4)
	check(patrol.explosions[0]["elapsed"] == 0.0, "explosion animation pauses")
	patrol.toggle_pause()
	patrol._update_explosions(0.3)
	check(patrol.explosions[0]["node"].get_child(0).frame > 0, "explosion sprite advances animation frames")
	patrol._update_debris(0.3)
	check(patrol.debris[0]["node"].position != debris_start, "wreckage drifts and tumbles after destruction")
	patrol._update_explosions(0.9)
	check(patrol.explosions.is_empty(), "explosion is removed after fading")
	patrol._update_debris(5.0)
	check(patrol.debris.is_empty(), "debris cleans up after its lifetime")
	patrol._spawn_enemy()
	enemy = patrol.enemies[0]["node"]
	enemy.position = patrol.player.position + Vector3(12, 0, 0)
	patrol.enemies[0]["fire_timer"] = 0.0
	patrol._update_enemies(0.0)
	check(patrol.enemy_torpedoes.size() == 1, "an in-range U-boat fires a torpedo")
	if not patrol.enemy_torpedoes.is_empty():
		check(patrol.enemy_torpedoes[0]["direction"].x < 0, "enemy torpedo travels towards the player")
		var before_pause: Vector3 = patrol.enemy_torpedoes[0]["node"].position
		patrol.toggle_pause()
		patrol._process(0.5)
		check(patrol.enemy_torpedoes[0]["node"].position == before_pause, "enemy torpedoes pause with the patrol")
		patrol.toggle_pause()
		patrol.player.position.y += 4.0
		patrol._update_enemy_torpedoes(1.0)
		check(patrol.hull == 100 and not patrol.enemy_torpedoes.is_empty(), "moving out of a torpedo's path avoids damage")
		patrol._update_enemy_torpedoes(6.0)
		check(patrol.enemy_torpedoes.is_empty(), "missed enemy torpedoes expire")
		patrol.player.position.y -= 4.0
		patrol._fire_enemy_torpedo(enemy)
		patrol._update_enemy_torpedoes(1.0)
		check(patrol.enemy_torpedoes.is_empty() and patrol.hull == 85, "enemy torpedo hits once and damages hull")
	patrol._remove_enemy(0)
	patrol.hull = 100
	patrol.invulnerable = 0
	patrol._spawn_enemy()
	enemy = patrol.enemies[0]["node"]
	enemy.position = Vector3(patrol.CONVOY_LINE_X - 1, 4, 0)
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
	for tick in range(3400):
		if patrol.ended:
			break
		patrol._process(1.0 / 60.0)
		check(patrol.enemies.size() <= patrol.ENEMY_LIMIT, "enemy count remains bounded")
		check(patrol.torpedoes.size() <= patrol.TORPEDO_LIMIT, "torpedo count remains bounded")
		check(patrol.charges.size() <= patrol.CHARGE_LIMIT, "depth charge count remains bounded")
		check(patrol.enemy_torpedoes.size() <= patrol.ENEMY_TORPEDO_LIMIT, "enemy torpedo count remains bounded")
		check(patrol.explosions.size() <= patrol.EXPLOSION_LIMIT, "explosion count remains bounded")
		check(patrol.debris.size() <= patrol.DEBRIS_LIMIT, "wreckage count remains bounded")
		if patrol.ended:
			break
		if tick % 60 == 0:
			await process_frame
	check(patrol.ended and patrol.elapsed >= patrol.DURATION and patrol.hull > 0 and patrol.convoy > 0 and patrol.kills > 0, "held fire survives a complete seeded patrol")
	var test_save: String = main.save_path
	main.queue_free()
	await process_frame
	var reloaded = load("res://main.tscn").instantiate()
	reloaded.save_path = test_save
	root.add_child(reloaded)
	await process_frame
	check(is_equal_approx(reloaded.audio.music.volume_db, linear_to_db(0.25)) and reloaded.audio.effect_level == 0.0 and not reloaded.haptics, "restarting applies saved feedback settings")
	reloaded.queue_free()
	await process_frame
	await create_timer(0.1).timeout
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save)) == OK, "test save is removed")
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

func _click_button(button: Button) -> void:
	var position := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	root.push_input(motion, true)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = position
	click.global_position = position
	click.pressed = true
	click.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(click, true)
	await process_frame
	click = click.duplicate()
	click.pressed = false
	click.button_mask = 0
	root.push_input(click, true)
	await process_frame
