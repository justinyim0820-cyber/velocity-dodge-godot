# Godot 4.x — Single-file mini game (Dodge)
# Create a Node2D scene and attach this script to the root.
# Press Play. Move with WASD/Arrow keys. Avoid red squares. Collect green squares.

extends Node2D

const W := 960
const H := 540

var rng := RandomNumberGenerator.new()

var player_pos := Vector2(W * 0.5, H * 0.5)
var player_r := 14.0
var player_speed := 320.0

var enemies: Array = []   # each: {pos:Vector2, vel:Vector2, r:float}
var gems: Array = []      # each: {pos:Vector2, r:float}
var score := 0
var best := 0
var game_over := false

var spawn_enemy_timer := 0.0
var spawn_gem_timer := 0.0
var difficulty_timer := 0.0

func _ready() -> void:
	rng.randomize()
	ProjectSettings.set_setting("display/window/size/viewport_width", W)
	ProjectSettings.set_setting("display/window/size/viewport_height", H)
	reset_game()

func reset_game() -> void:
	game_over = false
	score = 0
	enemies.clear()
	gems.clear()
	player_pos = Vector2(W * 0.5, H * 0.5)

	spawn_enemy_timer = 0.0
	spawn_gem_timer = 0.0
	difficulty_timer = 0.0

	for i in range(4):
		_spawn_enemy()
	for i in range(2):
		_spawn_gem()

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().quit()

	if game_over:
		if Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_R):
			reset_game()
		queue_redraw()
		return

	_handle_input(delta)

	# difficulty ramps up
	difficulty_timer += delta
	var diff := 1.0 + difficulty_timer / 20.0

	# spawn timers
	spawn_enemy_timer += delta
	spawn_gem_timer += delta

	if spawn_enemy_timer >= max(0.35, 1.05 / diff):
		spawn_enemy_timer = 0.0
		_spawn_enemy()

	if spawn_gem_timer >= 2.0:
		spawn_gem_timer = 0.0
		if gems.size() < 4:
			_spawn_gem()

	# move enemies
	for e in enemies:
		e.pos += e.vel * delta
		# bounce off walls
		if e.pos.x < e.r:
			e.pos.x = e.r
			e.vel.x *= -1.0
		elif e.pos.x > W - e.r:
			e.pos.x = W - e.r
			e.vel.x *= -1.0
		if e.pos.y < e.r:
			e.pos.y = e.r
			e.vel.y *= -1.0
		elif e.pos.y > H - e.r:
			e.pos.y = H - e.r
			e.vel.y *= -1.0

	# collisions: player vs enemies
	for e in enemies:
		if player_pos.distance_to(e.pos) <= (player_r + e.r):
			_end_game()
			queue_redraw()
			return

	# collisions: player vs gems
	for i in range(gems.size() - 1, -1, -1):
		var g = gems[i]
		if player_pos.distance_to(g.pos) <= (player_r + g.r):
			score += 1
			gems.remove_at(i)
			# tiny reward: nudge player speed slightly
			player_speed = min(520.0, player_speed + 8.0)

	queue_redraw()

func _handle_input(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_action_pressed("ui_left"):
		dir.x -= 1
	if Input.is_action_pressed("ui_right"):
		dir.x += 1
	if Input.is_action_pressed("ui_up"):
		dir.y -= 1
	if Input.is_action_pressed("ui_down"):
		dir.y += 1
	if dir.length_squared() > 0.0:
		dir = dir.normalized()

	player_pos += dir * player_speed * delta
	player_pos.x = clamp(player_pos.x, player_r, W - player_r)
	player_pos.y = clamp(player_pos.y, player_r, H - player_r)

func _spawn_enemy() -> void:
	var r := rng.randf_range(10.0, 18.0)
	var pos := _random_edge_spawn(r)
	var speed := rng.randf_range(160.0, 320.0) + enemies.size() * 6.0
	var ang := rng.randf_range(0.0, TAU)
	var vel := Vector2(cos(ang), sin(ang)) * speed

	# make it generally move toward center a bit
	var to_center := (Vector2(W * 0.5, H * 0.5) - pos).normalized()
	vel = vel.lerp(to_center * speed, 0.35)

	enemies.append({ "pos": pos, "vel": vel, "r": r })

func _spawn_gem() -> void:
	var r := 10.0
	var pos := Vector2(rng.randf_range(r, W - r), rng.randf_range(r, H - r))

	# avoid spawning on top of player/enemies
	if pos.distance_to(player_pos) < 80.0:
		return
	for e in enemies:
		if pos.distance_to(e.pos) < 60.0:
			return

	gems.append({ "pos": pos, "r": r })

func _random_edge_spawn(r: float) -> Vector2:
	var side := rng.randi_range(0, 3)
	match side:
		0: return Vector2(r, rng.randf_range(r, H - r))         # left
		1: return Vector2(W - r, rng.randf_range(r, H - r))     # right
		2: return Vector2(rng.randf_range(r, W - r), r)         # top
		_: return Vector2(rng.randf_range(r, W - r), H - r)     # bottom

func _end_game() -> void:
	game_over = true
	best = max(best, score)

func _draw() -> void:
	# background
	draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0.06, 0.07, 0.09), true)

	# gems (green)
	for g in gems:
		draw_circle(g.pos, g.r, Color(0.2, 0.9, 0.35))

	# enemies (red)
	for e in enemies:
		draw_circle(e.pos, e.r, Color(0.95, 0.25, 0.25))

	# player (blue)
	draw_circle(player_pos, player_r, Color(0.35, 0.7, 1.0))
	draw_circle(player_pos, player_r + 2.0, Color(1, 1, 1, 0.12))

	# UI
	var ui := "Score: %d   Best: %d   (R or Enter to restart)\nMove: Arrow Keys / WASD   Quit: Esc" % [score, best]
	var font := ThemeDB.fallback_font
drawdraw_string(font, Vector2(16, 26), ui, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.95, 0.95))

	if game_over:
		var msg := "GAME OVER\nPress R or Enter"
	var font := ThemeDB.fallback_font
		var size := 44
		var lines := msg.split("\n")
		var y := H * 0.5 - 20
		for line in lines:
			var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			draw_string(font, Vector2(W * 0.5 - w * 0.5, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1))
			y += 52
