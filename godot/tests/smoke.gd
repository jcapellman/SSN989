extends SceneTree

var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func _ship_has_geometry_at(ship: Node3D, x: float, y: float) -> bool:
	for part: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		var arrays := part.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := indices.size() if not indices.is_empty() else vertices.size()
		for i in range(0, count, 3):
			var a := indices[i] if not indices.is_empty() else i
			var b := indices[i + 1] if not indices.is_empty() else i + 1
			var c := indices[i + 2] if not indices.is_empty() else i + 2
			if Geometry3D.ray_intersects_triangle(Vector3(x, y, 3), Vector3(0, 0, -1), part.transform * vertices[a], part.transform * vertices[b], part.transform * vertices[c]) != null:
				return true
	return false

func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	main.save_path = "user://ssn989-native-smoke-test-%d.cfg" % OS.get_process_id()
	root.add_child(main)
	await process_frame
	main.victories = 0
	check(main.fleet["campaigns"].size() == 4, "archive loads four campaigns")
	var menu_buttons: Array[Node] = main.screen.find_children("*", "Button", false, false)
	if menu_buttons.size() != 6:
		check(false, "menu offers patrol, archive, settings, campaign, refit and record")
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
		check(main.screen.find_children("*", "LinkButton", true, false).is_empty(), "native archive does not show reference links")
		check(not main.screen.find_children("*", "ScrollContainer", true, false).is_empty(), "archive has a scrollable fleet list")
		var surface_buttons: Array[Node] = main.screen.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "VIEW SURFACE SHIP")
		check(surface_buttons.size() == 1 and main.screen.get_global_rect().encloses(surface_buttons[0].get_global_rect()), "each era exposes a visible surface ship preview")
		if not surface_buttons.is_empty():
			await _click_button(surface_buttons[0])
			var ships: Array[Node] = main.screen.find_children("SurfaceShip", "Node3D", true, false)
			check(ships.size() == 1 and ships[0].get_meta("era") == main.fleet["campaigns"][campaign_index]["id"], "surface preview loads the selected era's ship")
			await _click_button(main.screen.find_children("*", "Button", true, false)[0])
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
	var surface_ships = load("res://scripts/surface_ships.gd")
	var original_detail: bool = models.high_detail
	for detail in [false, true]:
		models.high_detail = detail
		for name in models.SHAPES.CLASSES.keys() + surface_ships.ERAS.values().map(func(spec): return spec["name"]) + ["HE 111 H-6"]:
			check(ResourceLoader.exists(models.model_path(name)), "an authored mesh ships for %s: %s" % [name, models.model_path(name)])
	models.high_detail = original_detail
	var bomber: Node3D = models.bomber()
	root.add_child(bomber)
	var wingspan := 0.0
	for piece: MeshInstance3D in bomber.find_children("*", "MeshInstance3D", true, false):
		wingspan = maxf(wingspan, (bomber.transform * piece.transform * piece.mesh.get_aabb()).size.z)
	check(is_equal_approx(snappedf(wingspan / 3.5, 0.02), snappedf(22.6 / 16.4, 0.02)), "bomber wingspan matches its published proportions")
	check(bomber.propellers.size() == 2 and bomber.propellers.all(func(rotor): return bomber.to_global(rotor.position).x < -0.5), "bomber has two airscrews and flies nose first")
	bomber.free()
	for era in surface_ships.ERAS:
		var ship: Node3D = surface_ships.create(era)
		var hull := ship.get_node("HullSectionSurface") as MeshInstance3D
		var hull_data: Array = hull.mesh.surface_get_arrays(0)
		var outward_side_faces := 0
		var inward_side_faces := 0
		for index in hull_data[Mesh.ARRAY_VERTEX].size():
			var vertex: Vector3 = hull_data[Mesh.ARRAY_VERTEX][index]
			var normal: Vector3 = hull_data[Mesh.ARRAY_NORMAL][index]
			if absf(vertex.z) > 0.5 and absf(normal.z) > 0.1:
				if vertex.z * normal.z > 0.0:
					outward_side_faces += 1
				else:
					inward_side_faces += 1
		check(outward_side_faces > 0 and inward_side_faces == 0, "surface ship hull faces outward for " + era)
		check(ship.get_child_count() >= 3 and ship.get_child_count() <= 14, "surface ship has detailed, batched geometry for " + era)
		check(ship.get_meta("vessel_name") == surface_ships.ERAS[era]["name"], "surface ship retains its era-specific identity")
		var hull_size := hull.mesh.get_aabb().size
		var spec: Dictionary = surface_ships.ERAS[era]
		check(absf(hull_size.z / hull_size.x - spec["beam"] / spec["length"]) < 0.01, "surface ship keeps its published length and beam for " + era)
		# Points just above each mast or raised gun's base, traced down to find any gap beneath it.
		for spot in {"ww2": [Vector2(-2.217, 1.75), Vector2(2.77, 0.6), Vector2(3.62, 0.86)], "coldwar": [Vector2(-0.925, 1.0), Vector2(-4.1, 0.9)], "modern": [Vector2(-1.755, 1.45), Vector2(-0.711, 1.45), Vector2(-3.5, 0.95)], "future": [Vector2(-0.66, 1.8)]}[era]:
			check(range(5).all(func(step): return _ship_has_geometry_at(ship, spot.x, spot.y - step * 0.05)), "mast or gun at %s is supported on the %s ship" % [spot, era])
		ship.free()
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
					var boat = models.submarine(name)
					root.add_child(boat)
					check(boat.propellers.size() == models.SHAPES.CLASSES[name][3] and boat.wakes.size() == boat.propellers.size(), "each shaft has a propeller and bubble wake for " + name)
					var angle: float = boat.propellers[0].rotation.z
					boat._process(0.1)
					check(boat.propellers[0].rotation.z != angle and boat.wakes[0].emitting and not boat.wakes[0].local_coords, "propeller turns and emits a world-space bubble trail for " + name)
					check(boat.get_child_count() >= 5 and boat.get_child_count() <= 18, "detailed model has bounded draw calls for " + name)
					var vertices := 0
					for piece: MeshInstance3D in boat.find_children("*", "MeshInstance3D", true, false):
						vertices += piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
						check(piece.material_override is ShaderMaterial and piece.material_override.get_shader_parameter("steel_detail") != null, "mapped steel material covers every model part for " + name)
					check(vertices > 4000, "model contains detailed geometry for " + name)
					check(boat.get_child(0).mesh is ArrayMesh, "hull is a class-shaped mesh for " + name)
					var hull_arrays: Array = boat.get_child(1).mesh.surface_get_arrays(0)
					var vertex: Vector3 = hull_arrays[Mesh.ARRAY_VERTEX][0]
					var normal: Vector3 = hull_arrays[Mesh.ARRAY_NORMAL][0]
					check(Vector3(vertex.x, vertex.y, 0).dot(normal) > 0, "hull normals face outward for " + name)
					var hull_bounds: AABB = boat.get_node("HullSection0").mesh.get_aabb()
					for section in range(1, 4):
						hull_bounds = hull_bounds.merge(boat.get_node("HullSection%d" % section).mesh.get_aabb())
					var shape: Array = models.SHAPES.CLASSES[name]
					check(absf(hull_bounds.size.x / 9.2 - shape[1] / shape[0]) < 0.006 and hull_bounds.size.z > 8.7 and hull_bounds.size.z < 9.21, "hull keeps the published length and beam for " + name)
					boat.free()
	var sargo: Node3D = models.submarine("SARGO CLASS")
	var tench: Node3D = models.submarine("TENCH CLASS")
	check(sargo.find_children("Fittings*", "MeshInstance3D", false, false)[0].mesh.get_aabb() != tench.find_children("Fittings*", "MeshInstance3D", false, false)[0].mesh.get_aabb(), "WWII fittings vary")
	sargo.free()
	tench.free()
	var old_boat: Node3D = models.submarine("TYPE VIIB")
	var future_boat: Node3D = models.submarine("SSN 989 ABYSSAL")
	check(old_boat.get_child(1).mesh.get_aabb().size.x * 1.5 < future_boat.get_child(1).mesh.get_aabb().size.x, "future hull has a visibly wider silhouette than a U-boat")
	old_boat.free()
	future_boat.free()
	main.show_menu()
	await process_frame
	main.screen.find_children("*", "Button", false, false)[2].pressed.emit()
	await process_frame
	var sliders: Array[Node] = main.screen.find_children("*", "HSlider", true, false)
	var switches: Array[Node] = main.screen.find_children("*", "CheckButton", true, false)
	check(sliders.size() == 2 and switches.size() == 2, "settings expose audio, haptic and graphics controls")
	if sliders.size() == 2 and switches.size() == 2:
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
	main.intros_seen["ww2"] = true
	main.screen.find_children("*", "Button", false, false)[0].pressed.emit()
	await process_frame
	var patrol = main.screen
	patrol.set_process(false)
	await process_frame
	var viewport_rect := root.get_visible_rect()
	for value in patrol.hud_values.values():
		check(viewport_rect.encloses(value.get_global_rect()) and value.size.x > 0 and value.size.y > 0, "patrol readout is visible within the viewport")
		check(value.get_global_rect().position.y > viewport_rect.size.y * 0.5 and value.get_global_rect().position.x >= 190 and value.get_global_rect().end.x <= viewport_rect.size.x - 200, "patrol readouts stay at the bottom between the touch controls")
		check(value.get_parent().get_parent() is MarginContainer, "patrol metrics have no individual boxes")
	var abort_button: Button = patrol.pause_panel.find_child("AbortButton", true, false)
	var resume_button: Button = patrol.pause_panel.find_child("ResumeButton", true, false)
	check(patrol.find_children("*", "Button", true, false).size() == 2 and not patrol.pause_panel.visible, "gameplay HUD has no buttons beyond the hidden pause menu")
	patrol.toggle_pause()
	await process_frame
	check(viewport_rect.encloses(abort_button.get_global_rect()) and viewport_rect.encloses(resume_button.get_global_rect()), "pause menu buttons are visible")
	for button in [resume_button, abort_button]:
		check(button.size.x >= 48 and button.size.y >= 48, "pause button has a touch target")
		var hud_touch := InputEventScreenTouch.new()
		hud_touch.index = 20
		hud_touch.pressed = true
		hud_touch.position = button.get_global_rect().get_center()
		patrol.touch._input(hud_touch)
		check(patrol.touch.stick_id == -1 and not patrol.touch.firing, "pressing a pause button does not trigger steering or fire")
	patrol.touch.reset_controls()
	check(patrol.paused and patrol.pause_panel.visible and patrol.status.text == "PATROL PAUSED", "pausing shows the pause menu")
	await _click_button(resume_button)
	check(not patrol.paused and not patrol.pause_panel.visible, "RESUME hides the pause menu and continues")
	patrol.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(patrol.paused and patrol.pause_panel.visible, "the back button opens the pause menu")
	patrol.toggle_pause()
	check(not patrol.status_panel.visible and patrol.status.text.is_empty(), "normal patrol has no instruction line")
	patrol.hull = 20
	patrol._refresh_hud()
	check(patrol.hull_bar.value == 20 and patrol.hull_fill.bg_color == Color("#ff8670"), "HUD highlights critical hull damage")
	patrol.hull = 100
	patrol._refresh_hud()
	check(patrol.seabed[0].find_children("*", "MultiMeshInstance3D", true, false).size() == 2, "seabed includes instanced pebbles and seaweed")
	check(patrol.find_children("Sunbeam*", "MeshInstance3D", false, false).size() == 5 and patrol.suspended_particles.amount == 100, "underwater atmosphere includes bounded beams and suspended particles")
	var ground_material := patrol.seabed[0].get_child(0).material_override as ShaderMaterial
	var water_material := patrol.get_node("WaterSurface").material_override as ShaderMaterial
	check(ground_material.get_shader_parameter("sand_detail") != null and water_material.get_shader_parameter("water_detail") != null, "seabed and water shaders use mapped textures")
	for variant in range(3):
		check(is_equal_approx(patrol.SEABED.height(-13.0, variant), patrol.SEABED.height(13.0, variant)), "seabed tile edges join without height seams")
	check(not is_equal_approx(patrol.SEABED.height(0.0, 0), patrol.SEABED.height(0.0, 1)), "adjacent seabed tiles have different terrain profiles")
	var boom: AudioStreamWAV = main.audio.sounds["sink"]
	var tail_energy := 0.0
	for sample in range(int(boom.mix_rate * 0.5), int(boom.mix_rate * 1.2), 50):
		tail_energy += absf(float(boom.data.decode_s16(sample * 2)) / 32767.0)
	check(boom.get_length() > 1.5 and tail_energy > 0.1, "explosion sound includes a sustained noisy rumble")
	check(patrol.player != null and patrol.camera.current, "patrol creates a 3D world and camera")
	check(patrol.get_node("SurfaceShip").get_meta("era") == "ww2", "WWII patrol uses its period surface ship")
	check(patrol.camera.projection == Camera3D.PROJECTION_ORTHOGONAL and patrol.camera.position.z > 0, "camera shows a side-on view")
	var view_top: float = patrol.camera.position.y + patrol.camera.size * 0.5
	var mast_top: float = patrol.WATER_SURFACE_Y + models.top(patrol.surface_ship)
	check(mast_top > patrol.WATER_SURFACE_Y + patrol.MIN_SKY_HEIGHT and view_top > mast_top + 0.075, "view grows upward to fit the escort's tallest mast on a wave crest")
	check(is_equal_approx(patrol.camera.position.y - patrol.camera.size * 0.5, patrol.VIEW_BOTTOM_Y), "seabed stays on the bottom edge of the view")
	var sky := patrol.get_node("MoonlitSky") as MeshInstance3D
	check(is_equal_approx(sky.position.y + sky.mesh.size.y * 0.5, view_top), "moonlit sky fills the view above the water")
	check(patrol.player.position.x < 0 and is_zero_approx(patrol.player.position.z), "player starts on the left gameplay plane")
	var rock_x: float = patrol.seabed[0].position.x
	var ship_x: float = patrol.surface_ship.position.x
	var water_mesh := patrol.get_node("WaterSurface").mesh as BoxMesh
	check(water_mesh.subdivide_width > 0 and water_mesh.subdivide_depth > 0, "water surface has enough geometry for waves")
	check(patrol.surface_ship.has_node("SurfaceWake"), "moving surface ship has a trailing wake")
	var start_position: Vector3 = patrol.player.position
	patrol.touch.steering = Vector2(1, -1)
	patrol._process(0.1)
	check(patrol.player.position.x > start_position.x and patrol.player.position.y > start_position.y and patrol.player.position.z == 0, "steering moves right and up in the side view")
	check(is_equal_approx(patrol.player.position.x - start_position.x, patrol.PLAYER_SUB_SPEED * 0.1 / sqrt(2.0)), "player submerged speed follows the common arcade scale")
	patrol.touch.steering = Vector2.ZERO
	check(patrol.seabed[0].position.x != rock_x, "seabed scrolls during patrol")
	check(patrol.surface_ship.position.x < ship_x and patrol.water_material.get_shader_parameter("wave_time") > 0.0, "surface ship and waves move during patrol")
	check(patrol.sky_material.get_shader_parameter("wave_time") == patrol.elapsed and patrol.beam_material.get_shader_parameter("wave_time") == patrol.elapsed, "moonlit clouds and beams animate on the wave clock")
	check(patrol.has_node("MoonlitSky") and patrol.get_node("Moonlight").light_color.b > patrol.get_node("Moonlight").light_color.r, "patrol has a moonlit sky and cool moonlight")
	var half_width: float = patrol.camera.size * 0.5 * viewport_rect.size.x / viewport_rect.size.y
	patrol.surface_ship.position.x = -half_width - patrol.SURFACE_WAKE_END + 0.01
	patrol._process(0.1)
	check(patrol.surface_ship.position.x > half_width + patrol.SURFACE_SHIP_BOW - 1.0, "surface ship wraps after the wake leaves the view")
	patrol.surface_ship.position.x = ship_x
	patrol.fire()
	check(patrol.torpedo_ammo == 23 and patrol.fire_timer == 3.0 and patrol.hud_values["torpedoes"].text == "23 / 24  3s", "firing consumes one torpedo and shows the three-second reload")
	patrol.fire()
	check(patrol.torpedo_ammo == 23 and patrol.torpedoes.size() == 1, "holding fire cannot bypass the reload")
	var shot_start: Vector3 = patrol.torpedoes[0]["node"].position
	patrol._update_torpedoes(0.1)
	check(patrol.torpedoes[0]["node"].position.x > shot_start.x, "untargeted torpedo travels right")
	patrol.torpedoes[0]["node"].queue_free()
	patrol.torpedoes.clear()
	patrol.enemy_timer = 100.0
	patrol.charge_timer = 100.0
	patrol._process(2.9)
	patrol.fire()
	check(patrol.torpedo_ammo == 23 and patrol.torpedoes.is_empty(), "torpedo remains unavailable before three seconds")
	patrol.toggle_pause()
	patrol._process(1.0)
	check(patrol.fire_timer > 0.0, "torpedo reload does not advance while paused")
	patrol.toggle_pause()
	patrol._process(0.11)
	patrol.fire()
	check(patrol.torpedo_ammo == 22 and patrol.torpedoes.size() == 1, "torpedo can be launched once the reload completes")
	patrol.torpedoes[0]["node"].queue_free()
	patrol.torpedoes.clear()
	patrol.fire_timer = 0.0
	patrol.torpedo_ammo = 0
	patrol.fire()
	check(patrol.torpedoes.is_empty() and patrol.torpedo_ammo == 0, "empty magazine prevents firing")
	patrol.torpedo_ammo = 23
	patrol.toggle_pause()
	var paused_elapsed: float = patrol.elapsed
	var paused_propeller: float = patrol.player.propellers[0].rotation.z
	var paused_ship: Vector3 = patrol.surface_ship.position
	var paused_wave: float = patrol.water_material.get_shader_parameter("wave_time")
	patrol._process(0.5)
	patrol.player._process(0.5)
	check(patrol.elapsed == paused_elapsed, "paused patrol does not advance")
	check(patrol.surface_ship.position == paused_ship and patrol.water_material.get_shader_parameter("wave_time") == paused_wave and patrol.wake_material.get_shader_parameter("wave_time") == paused_wave, "pause freezes surface ship, waves, and wake")
	check(patrol.sky_material.get_shader_parameter("wave_time") == paused_wave and patrol.beam_material.get_shader_parameter("wave_time") == paused_wave, "pause freezes drifting clouds and underwater beams")
	check(patrol.player.propellers[0].rotation.z == paused_propeller and patrol.player.wakes[0].speed_scale == 0, "pause freezes propulsion and bubble simulation")
	check(patrol.suspended_particles.speed_scale == 0, "pause freezes suspended particles")
	patrol.toggle_pause()
	check(patrol.suspended_particles.speed_scale == 1, "resuming restarts suspended particles")
	check(patrol.player.throttle == 1.0 and patrol.player.wakes[0].speed_scale > 0, "propulsion resumes after pausing")
	patrol._spawn_enemy()
	var enemy: Node3D = patrol.enemies[0]["node"]
	check(enemy.position.x == patrol.ENEMY_SPAWN_X and enemy.position.z == 0, "enemies enter from the right on the gameplay plane")
	patrol._update_enemies(0.0)
	check(not patrol.enemies[0]["marker"].visible, "regular enemies have no floating label")
	enemy.position = patrol.player.position + Vector3(10, 2, 0)
	patrol.fire()
	check(patrol.torpedoes.size() == 1 and not patrol.torpedoes[0].has("target"), "WWII torpedoes have no homing target")
	patrol._update_torpedoes(0.2)
	check(patrol.enemies.size() == 1 and patrol.torpedoes[0]["node"].position.y == patrol.player.position.y, "torpedo runs straight and misses an enemy at another depth")
	enemy.position.y = patrol.player.position.y
	patrol._update_torpedoes(0.1)
	check(patrol.enemies.is_empty() and patrol.score == 100, "torpedo sinks an enemy and scores")
	check(patrol.air_alert < 0, "a sinking does not summon a bomber before its debris surfaces")
	patrol._alert_aircraft(3.0, 0.0)
	check(patrol.air_alert < 0, "a bomber can fail to spot surfaced wreckage")
	patrol._alert_aircraft(3.0, 1.0)
	check(patrol.air_alert >= patrol.AIR_ARRIVAL_MIN and patrol.air_alert <= patrol.AIR_ARRIVAL_MAX and patrol.air_target_x == 3.0, "a spotting bomber arrives after a random delay to raid the wreckage")
	patrol._alert_aircraft(6.0, 0.0)
	patrol._alert_aircraft(-4.0, 1.0)
	check(patrol.air_queue == [-4.0] and patrol.air_target_x == 3.0, "wreckage surfacing during a raid still gets its own spotting chance and waits its turn")
	patrol.air_queue.clear()
	patrol._refresh_hud()
	check(patrol.status_panel.visible and "LUFTWAFFE ALERT" in patrol.status.text and viewport_rect.encloses(patrol.status.get_global_rect()), "HUD displays the air-raid warning within the viewport")
	check(main.audio.effects[posmod(main.audio.next_effect - 2, main.audio.effects.size())].stream == boom, "sinking plays the explosion sound through the settings-controlled audio")
	check(patrol.explosions.size() == 1 and patrol.explosions[0]["node"].get_child(0) is Sprite3D, "sinking an enemy creates a sprite explosion")
	check(patrol.debris.size() > 4, "sinking a boat breaks its hull and fittings into actual mesh debris")
	var debris_start: Vector3 = patrol.debris[0]["node"].position
	patrol.toggle_pause()
	patrol._process(0.4)
	check(patrol.explosions[0]["elapsed"] == 0.0, "explosion animation pauses")
	check(patrol.air_alert >= patrol.AIR_ARRIVAL_MIN, "air strike countdown pauses")
	patrol.toggle_pause()
	patrol._update_explosions(0.3)
	check(patrol.explosions[0]["node"].get_child(0).frame > 0, "explosion sprite advances animation frames")
	patrol._update_debris(0.3)
	check(patrol.debris[0]["node"].position != debris_start, "wreckage drifts and tumbles after destruction")
	patrol._update_explosions(0.9)
	check(patrol.explosions.is_empty(), "explosion is removed after fading")
	var floater: Dictionary = patrol.debris.filter(func(fragment: Dictionary) -> bool: return fragment["buoyancy"] > 0)[0]
	for tick in range(600):
		patrol._update_debris(1.0 / 60.0)
		if floater["surfaced"]:
			break
	check(floater["surfaced"] and absf(floater["node"].position.y - patrol.WATER_SURFACE_Y) < 0.1 and floater["wreck"]["spotted"], "buoyant wreckage floats up to the surface where it can be spotted")
	for tick in range(8):
		patrol._update_debris(5.0)
	check(patrol.debris.is_empty(), "debris cleans up after its lifetime")
	patrol._spawn_enemy()
	enemy = patrol.enemies[0]["node"]
	enemy.position = patrol.player.position + Vector3(12, 3, 0)
	patrol.enemies[0]["fire_timer"] = 0.0
	patrol._update_enemies(0.0)
	check(patrol.enemy_torpedoes.is_empty(), "enemy does not fire an unavoidable point-blank torpedo")
	enemy.position = patrol.player.position + Vector3(18, 3, 0)
	patrol._update_enemies(0.0)
	check(patrol.enemy_torpedoes.size() == 1, "an in-range U-boat fires a torpedo")
	check(patrol.enemies[0]["fire_timer"] <= 3.5, "U-boat reload is faster")
	if not patrol.enemy_torpedoes.is_empty():
		check(patrol.enemy_torpedoes[0]["direction"] == Vector3.LEFT, "enemy torpedo fires straight at the U-boat's depth, not toward the player")
		var before_pause: Vector3 = patrol.enemy_torpedoes[0]["node"].position
		patrol.toggle_pause()
		patrol._process(0.5)
		check(patrol.enemy_torpedoes[0]["node"].position == before_pause, "enemy torpedoes pause with the patrol")
		patrol.toggle_pause()
		patrol._update_enemy_torpedoes(1.0)
		check(patrol.hull == 100 and not patrol.enemy_torpedoes.is_empty() and patrol.enemy_torpedoes[0]["node"].position.y == before_pause.y, "torpedo stays at launch depth and misses a player at another depth")
		patrol._update_enemy_torpedoes(6.0)
		check(patrol.enemy_torpedoes.is_empty(), "missed enemy torpedoes expire")
		enemy.position.y = patrol.player.position.y
		patrol._fire_enemy_torpedo(enemy)
		patrol._update_enemy_torpedoes(1.0)
		check(patrol.enemy_torpedoes.is_empty() and patrol.hull == 85, "enemy torpedo hits once and damages hull")
		check(patrol.explosions.size() == 1 and patrol.explosions[0]["follow_player"], "weapon hit creates an explosion on the player's hull")
		if not patrol.explosions.is_empty():
			var impact: Node3D = patrol.explosions[0]["node"]
			check(impact.scale.x < 0.3, "player impact is smaller than a sinking explosion")
			patrol._damage_player(15)
			check(patrol.explosions.size() == 1, "invulnerability suppresses duplicate damage explosions")
			patrol.toggle_pause()
			patrol._process(0.2)
			check(patrol.explosions[0]["elapsed"] == 0.0, "player impact animation pauses")
			patrol.toggle_pause()
			var impact_start: Vector3 = patrol.player.position
			patrol.player.position.x += 0.5
			patrol._update_explosions(0.2)
			check(impact.position == patrol.player.position + Vector3(0, 0, 0.8) and impact.get_child(0).frame > 0, "impact animates and follows the moving hull")
			patrol.player.position = impact_start
			patrol._update_explosions(0.3)
			check(patrol.explosions.is_empty(), "subtle player impact quickly fades and cleans up")
	patrol._remove_enemy(0)
	patrol.hull = 100
	patrol.invulnerable = 0
	patrol._spawn_enemy()
	enemy = patrol.enemies[0]["node"]
	enemy.position = patrol.player.position + Vector3(6.0, 0, 0)
	patrol.invulnerable = 1.0
	patrol._update_enemies(0.0)
	check(patrol.hull == 20 and patrol.enemies.is_empty(), "ramming removes 80 percent hull even during weapon invulnerability")
	check(patrol.explosions.any(func(effect: Dictionary) -> bool: return effect["follow_player"]), "submarine collision also creates a player hull impact")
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
	patrol = main.screen
	patrol.set_process(false)
	await process_frame
	var reported_x: float = patrol.player.position.x
	patrol._alert_aircraft(reported_x, 1.0)
	patrol.player.position.x = 0.0
	for tick in range(101):
		if is_instance_valid(patrol.aircraft):
			break
		patrol._update_air_raid(0.1)
	await process_frame
	check(is_instance_valid(patrol.aircraft) and patrol.aircraft.position.y > patrol.WATER_SURFACE_Y, "bomber flies above the water surface")
	check(patrol.bomber_audio.get_parent() == patrol.aircraft and patrol.bomber_audio.playing and patrol.bomber_audio.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "bomber carries a looping positional engine sound")
	check(is_zero_approx(db_to_linear(patrol.bomber_audio.volume_db)), "bomber engine respects saved muted effects")
	var drop_events: Array[String] = []
	patrol.feedback.connect(func(kind: String) -> void: drop_events.append(kind))
	for tick in range(35):
		patrol._update_air_raid(0.1)
	await create_timer(0.1).timeout
	check(is_instance_valid(patrol.aircraft) and patrol.bombs.size() == 1, "a bomber pass drops a single bomb")
	check(drop_events.count("bomb_drop") == 1 and main.audio.sounds["bomb_drop"] != main.audio.sounds["bomb"], "the bomb release has a separate sound from detonation")
	if not patrol.bombs.is_empty():
		check(absf(patrol.bombs[0]["node"].position.x - reported_x) <= patrol.AIR_AIM_ERROR + 1.2, "the bomb targets the spotted wreckage with aiming error")
		var bomb_position: Vector3 = patrol.bombs[0]["node"].position
		var aircraft_position: Vector3 = patrol.aircraft.position
		patrol.toggle_pause()
		check(patrol.bomber_audio.stream_paused, "pausing suspends the bomber engine")
		patrol._process(1.0)
		check(patrol.bombs[0]["node"].position == bomb_position and patrol.aircraft.position == aircraft_position, "pausing freezes aircraft and falling bombs")
		patrol.toggle_pause()
		check(not patrol.bomber_audio.stream_paused, "resuming restarts the bomber engine")
		patrol.bombs[0]["node"].position = patrol.player.position + Vector3(0, 0.2, 0)
		patrol._update_air_raid(0.1)
		check(patrol.hull == 70, "air-dropped bombs explode and damage the player")
		check(main.audio.effects[posmod(main.audio.next_effect - 2, main.audio.effects.size())].stream == main.audio.sounds["bomb"], "bomb detonation plays an explosion effect")
		patrol.invulnerable = 0.0
		var stern_bomb: Node3D = patrol.MODELS.bomb()
		patrol.add_child(stern_bomb)
		stern_bomb.position = patrol.player.position + Vector3(-3.8, 1.2, 0)
		patrol.bombs.append({"node": stern_bomb, "speed": 10.0, "life": 8.0})
		patrol._update_air_raid(0.1)
		check(patrol.hull == 70 - 30 and patrol.bombs.is_empty(), "a falling bomb striking the hull end is detected between frames")
		patrol.invulnerable = 0.0
		var clear_bomb: Node3D = patrol.MODELS.bomb()
		patrol.add_child(clear_bomb)
		clear_bomb.position = patrol.player.position + Vector3(5.0, 1.2, 0)
		patrol.bombs.append({"node": clear_bomb, "speed": 10.0, "life": 8.0})
		patrol._update_air_raid(0.1)
		check(patrol.hull == 40 and patrol.bombs.size() == 1, "a bomb clear of the hull falls past the submarine")
		patrol.bombs[0]["node"].queue_free()
		patrol.bombs.clear()
		patrol._spawn_enemy()
		var bombed: Node3D = patrol.enemies[0]["node"]
		bombed.position = Vector3(10.0, 2.0, 0)
		var own_goal: Node3D = patrol.MODELS.bomb()
		patrol.add_child(own_goal)
		own_goal.position = bombed.position + Vector3(2.0, 0.8, 0)
		patrol.bombs.append({"node": own_goal, "speed": 10.0, "life": 8.0})
		var score_before: int = patrol.score
		var kills_before: int = patrol.kills
		patrol._update_air_raid(0.1)
		check(patrol.enemies.is_empty() and patrol.score == score_before and patrol.kills == kills_before and patrol.hull == 40, "German bombs can sink German boats without crediting the player")
	var departing_audio: AudioStreamPlayer3D = patrol.bomber_audio
	for tick in range(100):
		patrol._update_air_raid(0.1)
	check(not is_instance_valid(patrol.aircraft) and patrol.bombs.is_empty(), "aircraft and bombs leave or expire after a pass")
	await process_frame
	check(not is_instance_valid(departing_audio), "departing aircraft cleans up its engine audio")
	patrol.air_queue.append(-6.0)
	patrol._update_air_raid(0.1)
	check(patrol.air_queue.is_empty() and patrol.air_alert > 0 and patrol.air_target_x == -6.0, "wreckage spotted during a raid summons its own bomber once the sky clears")
	main.start_patrol()
	patrol = main.screen
	patrol.set_process(false)
	await process_frame
	var combat_events: Array[String] = []
	patrol.feedback.connect(func(kind: String) -> void: combat_events.append(kind))
	patrol.surface_ship.position.x = 24
	patrol.charge_timer = 0
	patrol._process(0.01)
	check(patrol.charges.is_empty(), "offscreen escort does not release a depth charge")
	patrol.surface_ship.position = Vector3(1, patrol.WATER_SURFACE_Y, -4)
	patrol.charge_timer = 0
	var release_channel: int = main.audio.next_effect
	patrol._process(0.0)
	var test_charge: Node3D = patrol.charges[0]
	check(test_charge.position == patrol.surface_ship.position + Vector3(patrol.CHARGE_STERN_X, 0.3, 0), "depth charge originates at the escort stern")
	check(combat_events.count("charge_drop") == 1, "depth charge release plays a sound")
	check(main.audio.effects[release_channel].stream == main.audio.sounds["charge_drop"], "release audio goes through the effects mixer")
	patrol.surface_ship.position.x -= 2
	check(is_equal_approx(test_charge.position.x, 1 + patrol.CHARGE_STERN_X), "released charge no longer follows the ship")
	var ground_y: float = patrol._seabed_height(test_charge.position.x)
	test_charge.position.y = ground_y + 0.5
	var blast_channel: int = main.audio.next_effect
	patrol._update_charges(1.0)
	check(patrol.charges.is_empty() and patrol.explosions.size() == 1 and is_equal_approx(patrol.explosions[0]["node"].position.y, ground_y), "depth charge explodes at the scrolling seabed height")
	check(combat_events.count("charge_blast") == 1, "seabed detonation plays a sound")
	check(main.audio.effects[blast_channel].stream == main.audio.sounds["charge_blast"], "seabed explosion uses the effects mixer")
	for sound_name in ["charge_drop", "charge_blast", "torpedo_run", "fire"]:
		var sound: AudioStreamWAV = main.audio.sounds[sound_name]
		var energy := 0.0
		for i in range(0, sound.data.size() / 2, 100):
			energy += absf(float(sound.data.decode_s16(i * 2)) / 32767.0)
		check(energy > 0.1, sound_name + " contains audible samples")
	patrol._update_charges(1.0)
	check(combat_events.count("charge_blast") == 1, "seabed detonation plays only once")
	patrol._update_explosions(2.0)
	patrol._spawn_charge()
	test_charge = patrol.charges[0]
	test_charge.position = patrol.player.position + Vector3(0, 3, -4)
	patrol._update_charges(1.5)
	check(patrol.hull == 80 and patrol.charges.is_empty() and combat_events.count("charge_blast") == 2, "falling charge hits on the side-view gameplay plane")
	patrol.fire()
	patrol._spawn_enemy()
	patrol._fire_enemy_torpedo(patrol.enemies[0]["node"])
	await create_timer(0.1).timeout
	var player_shot = patrol.torpedoes[0]["node"]
	var hostile_shot = patrol.enemy_torpedoes[0]["node"]
	var friendly_x: float = player_shot.position.x
	var hostile_x: float = hostile_shot.position.x
	var enemy_x: float = patrol.enemies[0]["node"].position.x
	patrol._update_torpedoes(0.1)
	patrol._update_enemy_torpedoes(0.1)
	patrol._update_enemies(0.1)
	check(is_equal_approx(player_shot.position.x - friendly_x, patrol.PLAYER_TORPEDO_SPEED * 0.1), "Mark 14 runs at its scaled high speed")
	check(is_equal_approx(hostile_x - hostile_shot.position.x, patrol.ENEMY_TORPEDO_SPEED * 0.1), "G7a runs at its scaled high speed")
	check(is_equal_approx(enemy_x - patrol.enemies[0]["node"].position.x, patrol.ENEMY_SUB_SPEED * 0.1), "Type VIIB moves at its scaled submerged speed")
	check(is_equal_approx(patrol.PLAYER_TORPEDO_SPEED / patrol.PLAYER_SUB_SPEED, 46.0 / 8.75) and is_equal_approx(patrol.ENEMY_TORPEDO_SPEED / patrol.ENEMY_SUB_SPEED, 44.0 / 8.0), "historical torpedo-to-submarine speed ratios are preserved")
	check(combat_events.count("fire") == 2, "player and enemy torpedo launches both play audio")
	for shot in [player_shot, hostile_shot]:
		var body := shot.get_child(0) as MeshInstance3D
		var expected_ratio := 7.19 / 66.5 if shot == hostile_shot else 6.25 / 93.6
		check(absf((body.mesh as CapsuleMesh).height * shot.scale.x / 9.2 - expected_ratio) < 0.002, "torpedo model matches its historical length relative to the submarine")
		check(not (body.material_override as StandardMaterial3D).emission_enabled, "WWII torpedo has no artificial glowing paint")
		check(shot.propellers.size() == 2 and shot.wakes.size() == 1 and shot.wakes[0].emitting and not shot.wakes[0].local_coords, "torpedo has two propellers and a world-space bubble trail")
		check(shot.get_node("TorpedoSound").stream == main.audio.sounds["torpedo_run"] and shot.get_node("TorpedoSound").playing, "torpedo plays a loop while moving")
		check(is_zero_approx(db_to_linear(shot.get_node("TorpedoSound").volume_db)), "torpedo sound respects muted effects")
		var before: float = shot.propellers[0].rotation.z
		var before_second: float = shot.propellers[1].rotation.z
		shot._process(0.1)
		check(angle_difference(before, shot.propellers[0].rotation.z) > 0 and angle_difference(before_second, shot.propellers[1].rotation.z) < 0, "torpedo propellers counter-rotate")
	patrol.toggle_pause()
	check(player_shot.propulsion_paused and hostile_shot.propulsion_paused and player_shot.wakes[0].speed_scale == 0 and player_shot.get_node("TorpedoSound").stream_paused, "pausing freezes torpedo sound, bubbles and propellers")
	patrol.toggle_pause()
	check(not player_shot.propulsion_paused and not player_shot.get_node("TorpedoSound").stream_paused, "resuming restores torpedo propulsion and audio")
	patrol._update_torpedoes(5.0)
	patrol._update_enemy_torpedoes(7.0)
	await process_frame
	check(not is_instance_valid(player_shot) and not is_instance_valid(hostile_shot), "expired torpedoes clean up their sounds and wakes")
	main.start_patrol()
	patrol = main.screen
	patrol.set_process(false)
	await process_frame
	patrol.rng.seed = 1234
	patrol.touch.firing = true
	var scenery_covered := true
	for tick in range(3400):
		if patrol.ended:
			break
		if not patrol.enemies.is_empty():
			var nearest: Node3D = patrol.enemies[0]["node"]
			for contact in patrol.enemies:
				if contact["node"].position.x < nearest.position.x:
					nearest = contact["node"]
			patrol.player.position.y = nearest.position.y
		else:
			patrol.player.position.y = 6.0
		var cruise_x := -12.0
		if not patrol.bombs.is_empty() and patrol.air_target_x <= -2.0:
			cruise_x = 4.0
		for charge in patrol.charges:
			if absf(charge.position.x - cruise_x) < 2.0 and absf(charge.position.y - patrol.player.position.y) < 3.0:
				cruise_x -= 4.0
		patrol.player.position.x = cruise_x
		patrol._process(1.0 / 60.0)
		var left_edge := INF
		var right_edge := -INF
		for tile in patrol.seabed:
			left_edge = minf(left_edge, tile.position.x - 13.0)
			right_edge = maxf(right_edge, tile.position.x + 13.0)
		scenery_covered = scenery_covered and left_edge <= -22.0 and right_edge >= 22.0
		check(patrol.enemies.size() <= patrol.ENEMY_LIMIT, "enemy count remains bounded")
		check(patrol.torpedoes.size() <= patrol.TORPEDO_LIMIT, "torpedo count remains bounded")
		check(patrol.charges.size() <= patrol.CHARGE_LIMIT, "depth charge count remains bounded")
		check(patrol.enemy_torpedoes.size() <= patrol.ENEMY_TORPEDO_LIMIT, "enemy torpedo count remains bounded")
		check(patrol.explosions.size() <= patrol.EXPLOSION_LIMIT, "explosion count remains bounded")
		check(patrol.debris.size() <= patrol.DEBRIS_LIMIT, "wreckage count remains bounded")
		check(patrol.bombs.size() <= patrol.BOMB_LIMIT, "air-raid bomb count remains bounded")
		if patrol.ended:
			break
		if tick % 60 == 0:
			await process_frame
	check(patrol.ended and patrol.elapsed >= patrol.DURATION and patrol.hull > 0 and patrol.convoy > 0 and patrol.kills > 0, "depth-matched fire and bomb avoidance survive a complete seeded patrol (time %.1f, hull %d, convoy %d, kills %d)" % [patrol.elapsed, patrol.hull, patrol.convoy, patrol.kills])
	check(scenery_covered, "scrolling seabed covers the landscape viewport through tile wraps")
	var test_save: String = main.save_path
	await _test_career(main)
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

func _buttons(main: Node, text: String) -> Array:
	return main.screen.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == text)

func _launch(main: Node, campaign_index: int, mission_index: int) -> Node:
	main.selected_campaign = campaign_index
	main.selected_mission = mission_index
	main._launch_patrol()
	await process_frame
	var patrol: Node = main.screen
	patrol.set_process(false)
	return patrol

func _test_career(main: Node) -> void:
	main.completed.clear()
	main.intros_seen.clear()
	main._select_next()
	check(main.selected_campaign == 0 and main.selected_mission == 0 and main._rank(0) == "Ensign", "new career starts at the first WWII mission as an ensign")
	check(not main._mission_unlocked(0, 1) and not main._campaign_unlocked(1), "later missions and campaigns start locked")
	main.start_patrol()
	await process_frame
	check(not _buttons(main, "SKIP").is_empty() and not _buttons(main, "NEXT").is_empty(), "a new campaign opens with a skippable intro cutscene")
	_buttons(main, "SKIP")[0].pressed.emit()
	await process_frame
	check(main.screen.get("mission") == "escort", "skipping the intro starts the first mission")
	main.start_patrol()
	await process_frame
	check(main.screen.get("mission") == "escort", "the intro plays only once per session")

	var ids: Array = main.fleet["missionIds"]
	for campaign_index in range(4):
		for mission_index in range(4):
			var patrol: Node = await _launch(main, campaign_index, mission_index)
			var campaign: Dictionary = main.fleet["campaigns"][campaign_index]
			var stage: Dictionary = campaign["fleet"][mission_index]
			check(patrol.mission == ids[mission_index] and patrol.era == campaign["id"] and patrol.player_class == stage["player"]["name"] and patrol.enemy_class == stage["enemy"]["name"], "every campaign mission configures its vessels and objective")
			check(patrol.goal == int(campaign["goals"][ids[mission_index]]) and patrol.speed_scale > 0.0, "mission goals and vessel performance come from campaign data")
	var flagship: Node = await _launch(main, 0, 3)
	check(flagship.boss_class == "TYPE XXI", "the final WWII mission carries the Type XXI boss")

	var mines: Node = await _launch(main, 0, 1)
	mines._spawn_mine()
	mines.fire()
	mines.torpedoes[0]["node"].position = mines.mines[0]["node"].position - Vector3(0.5, 0, 0)
	mines._update_mines(0.0)
	check(mines.mines_cleared == 1 and mines.mines.is_empty(), "a torpedo clears a visible mine")
	mines._spawn_mine()
	mines.mines[0]["node"].position = mines.player.position
	mines._update_mines(0.0)
	check(mines.hull == 70, "touching a mine damages the hull")
	mines.mines_cleared = mines.goal
	mines._process(0.01)
	check(mines.ended, "clearing the field completes the mission")
	await process_frame

	var deep: Node = await _launch(main, 0, 2)
	deep._spawn_enemy(true)
	check(deep.enemies[0]["health"] == deep.BOSS_HEALTH and deep.boss_spawned, "the flagship is a tougher boss target")
	for hit in range(deep.BOSS_HEALTH):
		deep._hit_enemy(0)
	check(deep.boss_sunk and deep.kills == 1, "sinking the flagship takes several torpedo hits")
	deep.kills = deep.goal
	deep._process(0.01)
	check(deep.ended, "defeating the fleet and flagship completes the hunt")
	await process_frame

	var salvage: Node = await _launch(main, 0, 3)
	salvage._spawn_capsule()
	salvage.capsules[0]["node"].position = salvage.player.position
	salvage._update_capsules(0.0)
	check(salvage.capsules_collected == 1 and salvage.capsules.is_empty(), "touching a capsule recovers it")
	salvage.capsules_collected = salvage.goal
	salvage._process(0.01)
	check(salvage.ended, "recovering every capsule completes the salvage")
	await process_frame

	main.completed.clear()
	for mission_index in range(4):
		main.active_campaign = 0
		main.active_mission = mission_index
		main._patrol_finished(true, 100, "Test victory")
		await process_frame
		if mission_index < 3:
			check(main._rank(0) == main.fleet["campaigns"][0]["ranks"][mission_index + 1] and not _buttons(main, "NEXT MISSION").is_empty(), "each victory promotes the commander and offers the next mission")
	check(not _buttons(main, "SKIP").is_empty(), "finishing a campaign plays its ending cutscene before the results")
	while not _buttons(main, "CONTINUE").is_empty() or not _buttons(main, "NEXT").is_empty():
		(_buttons(main, "CONTINUE") + _buttons(main, "NEXT"))[0].pressed.emit()
		await process_frame
	check(main._rank(0) == "Commander" and main._campaign_unlocked(1) and not _buttons(main, "NEXT MISSION").is_empty(), "completing a campaign unlocks the next generation")
	var service := ConfigFile.new()
	check(service.load(main.save_path) == OK and service.get_value("service", "missions").size() == 4, "completed missions persist in the native save")
	main.completed.clear()
	main._load_progress()
	check(main.completed.size() == 4, "completed missions load from the save")
	main._select_next()
	check(main.selected_campaign == 1 and main.selected_mission == 0, "the career resumes at the next unfinished mission")
	main.show_campaign()
	await process_frame
	check(not _buttons(main, "PLAY").is_empty(), "the campaign screen lists playable missions")
	await _test_extras(main)

func _vertex_count(node: Node) -> int:
	var total := 0
	for piece: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for surface in range(piece.mesh.get_surface_count()):
			total += piece.mesh.surface_get_array_len(surface)
	return total

func _test_high_detail(main: Node) -> void:
	main.show_settings()
	await process_frame
	var toggle: CheckButton = main.screen.find_child("HighDetailToggle", true, false)
	check(toggle != null and not toggle.button_pressed and not main.high_detail, "high detail models are off by default")
	toggle.button_pressed = true
	check(main.high_detail and main.MODELS.high_detail, "the settings toggle enables high detail models")
	for name in ["SARGO CLASS", "TYPE VIIC", "VIRGINIA CLASS", "YASEN CLASS", "SSN 989 ABYSSAL"]:
		main.MODELS.high_detail = false
		var low: Node3D = main.MODELS.submarine(name)
		var low_count := _vertex_count(low)
		main.MODELS.high_detail = true
		var high: Node3D = main.MODELS.submarine(name)
		check(_vertex_count(high) > low_count * 3, "%s has far denser geometry in high detail" % name)
		check((high.find_child("HullSection0", true, false) as MeshInstance3D).material_override.shader.resource_path.ends_with("hull_high.gdshader"), "%s uses the high detail hull shader" % name)
		check((low.find_child("HullSection0", true, false) as MeshInstance3D).material_override.shader.resource_path.ends_with("hull_weathering.gdshader"), "%s keeps the original shader in low detail" % name)
		low.free()
		high.free()
	for era in ["ww2", "coldwar", "modern", "future"]:
		var ship: Node3D = main.SURFACE_SHIPS.create(era)
		check((ship.find_child("HullSectionSurface", true, false) as MeshInstance3D).material_override is ShaderMaterial, "%s surface ship uses the high detail hull" % era)
		ship.free()
	toggle.button_pressed = false
	check(not main.high_detail and not main.MODELS.high_detail, "high detail can be switched back to low")
	main.show_menu()
	await process_frame

func _test_extras(main: Node) -> void:
	await _test_high_detail(main)
	main.credits = 0
	main.upgrades = {"hull": 0, "torpedo": 0}
	main.buy_upgrade("hull")
	check(main.upgrades["hull"] == 0, "refits need credits")
	main.credits = 500
	main.buy_upgrade("hull")
	main.buy_upgrade("torpedo")
	check(main.credits == 300 and main.upgrades["hull"] == 1 and main.upgrades["torpedo"] == 1, "refits spend credits")
	var refit: Node = await _launch(main, 0, 0)
	check(refit.armor == 1 and refit.torpedo_bonus == 1, "refits apply to the patrol")
	refit._damage_player(20)
	check(refit.hull == 83 and refit.damage_taken == 17, "hull refit reduces damage")
	refit.kills = 4
	refit._spawn_enemy()
	refit._destroy_enemy(0)
	check(refit.hull == 100, "the fifth sinking repairs the hull")
	check(FileAccess.get_file_as_string("res://export_presets.cfg").contains('include_filter="*.json"'), "the Android export includes the JSON archive")

	main.medals.clear()
	main.credits = 0
	main.active_campaign = 0
	main.active_mission = 0
	var clean: Node = await _launch(main, 0, 0)
	clean.convoy = 3
	main._patrol_finished(true, 1200, "Test")
	await process_frame
	check(main.credits == 220 and main.medals.has("ww2/victory") and main.medals.has("ww2/unscathed") and main.medals.has("ww2/protector"), "victory pays credits and awards medals")
	check(main.achievements.has("first_victory") and main.achievements.has("high_scorer") and main.high_scores.any(func(entry: Dictionary) -> bool: return entry["score"] == 1200), "achievements and high scores are recorded")
	var save := ConfigFile.new()
	check(save.load(main.save_path) == OK and save.get_value("career", "credits") == 220 and save.get_value("service", "medals").has("ww2/victory"), "credits and medals persist")
	main.credits = 0
	main.medals.clear()
	main.upgrades = {"hull": 0, "torpedo": 0}
	main._load_progress()
	check(main.credits == 220 and main.medals.has("ww2/unscathed") and main.upgrades["hull"] == 1, "credits, medals, and refits load from the save")
	main.show_record()
	await process_frame
	check(main.screen.get_child_count() > 0 and main.high_scores.size() >= 1, "the service record screen opens")
	main.show_refit()
	await process_frame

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
