extends Node3D
const BOTS_N := 20
var player: CharacterBody3D
var cam: Camera3D
var zone_mesh: MeshInstance3D
var hud: Control
var yaw := 0.0
var pitch := 0.3
var vy := 0.0
var hp := 100.0
var mag := 30
var reserve := 120
var kills := 0
var reload_t := 0.0
var fire_t := 0.0
var zone_r := 150.0
var t := 0.0
var state := "play"
var bots: Array = []
var touches := {}
var rects := {}
var jump_req := false
var reload_req := false

func _ready():
	randomize()
	var sz = get_viewport().get_visible_rect().size
	var s = sz.y * 0.2
	rects = {
		"fire": Rect2(sz.x - s * 1.5, sz.y - s * 1.6, s * 1.2, s * 1.2),
		"jump": Rect2(sz.x - s * 2.9, sz.y - s * 1.2, s, s),
		"reload": Rect2(sz.x - s * 1.3, sz.y - s * 3.0, s, s),
		"sprint": Rect2(sz.x - s * 2.9, sz.y - s * 2.4, s, s)}
	_world()
	_player()
	for i in BOTS_N:
		_bot()
	_hud()

func _box(pos: Vector3, size: Vector3, col: Color):
	var b := StaticBody3D.new()
	b.position = pos
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	m.material_override = mat
	var c := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	c.shape = sh
	b.add_child(m)
	b.add_child(c)
	add_child(b)

func _world():
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	add_child(sun)
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400), Color(0.25, 0.45, 0.2))
	for i in 40:
		var p = Vector3(randf_range(-170, 170), 0, randf_range(-170, 170))
		if p.length() < 25:
			continue
		var h = randf_range(4, 9)
		_box(p + Vector3(0, h / 2, 0), Vector3(randf_range(6, 12), h, randf_range(6, 12)), Color(0.55, 0.55, 0.55))
	for i in 100:
		var p = Vector3(randf_range(-190, 190), 0, randf_range(-190, 190))
		if p.length() < 15:
			continue
		_box(p + Vector3(0, 2, 0), Vector3(0.7, 4, 0.7), Color(0.4, 0.28, 0.15))
		_box(p + Vector3(0, 5, 0), Vector3(3.5, 3, 3.5), Color(0.1, 0.35, 0.1))
	zone_mesh = MeshInstance3D.new()
	zone_mesh.mesh = TorusMesh.new()
	var zm := StandardMaterial3D.new()
	zm.albedo_color = Color.RED
	zm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	zone_mesh.material_override = zm
	zone_mesh.position.y = 1.0
	add_child(zone_mesh)

func _capsule_body(col: Color) -> CharacterBody3D:
	var b := CharacterBody3D.new()
	var m := MeshInstance3D.new()
	m.mesh = CapsuleMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	m.material_override = mat
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	b.add_child(m)
	b.add_child(c)
	return b

func _player():
	player = _capsule_body(Color(0.9, 0.65, 0.1))
	player.position = Vector3(0, 1.2, 0)
	add_child(player)
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true

func _bot():
	var b = _capsule_body(Color.from_hsv(randf(), 0.6, 0.8))
	b.position = Vector3(randf_range(-120, 120), 1.2, randf_range(-120, 120))
	if b.position.length() < 25:
		b.position.x += 50
	b.set_meta("hp", 100.0)
	b.set_meta("dead", false)
	b.set_meta("shot", 0.0)
	b.set_meta("wp", b.position)
	add_child(b)
	bots.append(b)

func _hud():
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(hud)
	hud.draw.connect(_draw_hud)

func _alive() -> int:
	return bots.filter(func(b): return not b.get_meta("dead")).size()

func _draw_hud():
	var f = ThemeDB.fallback_font
	var fs = int(hud.size.y * 0.045)
	hud.draw_rect(Rect2(20, 20, 300, 24), Color(0, 0, 0, 0.5))
	hud.draw_rect(Rect2(20, 20, 300 * clamp(hp / 100.0, 0.0, 1.0), 24), Color.RED)
	hud.draw_string(f, Vector2(20, 90), "Ammo %d/%d   Alive %d   Kills %d   Zone %dm" % [mag, reserve, _alive(), kills, int(zone_r)], HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	for k in rects:
		hud.draw_rect(rects[k], Color(1, 1, 1, 0.25))
		hud.draw_string(f, rects[k].position + Vector2(6, rects[k].size.y * 0.6), k.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.7))
	for id in touches:
		if touches[id].kind == "move":
			hud.draw_circle(touches[id].start, hud.size.y * 0.12, Color(1, 1, 1, 0.15))
			hud.draw_circle(touches[id].pos, hud.size.y * 0.05, Color(1, 1, 1, 0.4))
	if state != "play":
		var msg = "VICTORY" if state == "won" else "DEFEAT"
		hud.draw_string(f, Vector2(hud.size.x * 0.3, hud.size.y * 0.45), msg + "  Kills: %d" % kills, HORIZONTAL_ALIGNMENT_LEFT, -1, fs * 2)
		hud.draw_string(f, Vector2(hud.size.x * 0.3, hud.size.y * 0.6), "Tap to play again", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)

func _input(e):
	if e is InputEventScreenTouch:
		if e.pressed:
			if state != "play":
				get_tree().reload_current_scene()
				return
			var kind = ""
			for k in rects:
				if rects[k].has_point(e.position):
					kind = k
			if kind == "":
				kind = "move" if e.position.x < hud.size.x * 0.4 else "look"
			touches[e.index] = {"kind": kind, "start": e.position, "pos": e.position}
			if kind == "jump":
				jump_req = true
			if kind == "reload":
				reload_req = true
		else:
			touches.erase(e.index)
	elif e is InputEventScreenDrag:
		if touches.has(e.index):
			touches[e.index].pos = e.position
			if touches[e.index].kind == "look":
				yaw -= e.relative.x * 0.005
				pitch = clamp(pitch - e.relative.y * 0.005, -0.4, 1.0)

func _ray(from: Vector3, to: Vector3, ex: Array) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q)

func _physics_process(d):
	if state != "play":
		return
	t += d
	zone_r = lerp(150.0, 12.0, clamp((t - 20.0) / 240.0, 0.0, 1.0))
	var tm = zone_mesh.mesh as TorusMesh
	tm.inner_radius = zone_r - 0.6
	tm.outer_radius = zone_r
	_move_player(d)
	_update_bots(d)
	_update_cam()
	if Vector2(player.position.x, player.position.z).length() > zone_r:
		hp -= 3.0 * d
	if hp <= 0:
		state = "lost"
	elif _alive() == 0:
		state = "won"
	hud.queue_redraw()

func _move_player(d):
	var mv := Vector2.ZERO
	var fire := false
	var spr := false
	for id in touches:
		var tt = touches[id]
		if tt.kind == "move":
			mv = ((tt.pos - tt.start) / (hud.size.y * 0.12)).limit_length(1.0)
		elif tt.kind == "fire":
			fire = true
		elif tt.kind == "sprint":
			spr = true
	var dir = Basis(Vector3.UP, yaw) * Vector3(mv.x, 0, mv.y) * (9.0 if spr else 5.5)
	if player.is_on_floor():
		vy = -1.0
		if jump_req:
			vy = 7.0
	else:
		vy -= 20.0 * d
	player.rotation.y = yaw
	player.velocity = Vector3(dir.x, vy, dir.z)
	player.move_and_slide()
	jump_req = false
	if reload_req and reload_t <= 0 and mag < 30 and reserve > 0:
		reload_t = 1.6
	reload_req = false
	if reload_t > 0:
		reload_t -= d
		if reload_t <= 0:
			var n = min(30 - mag, reserve)
			mag += n
			reserve -= n
	fire_t -= d
	if fire and reload_t <= 0 and fire_t <= 0:
		if mag > 0:
			mag -= 1
			fire_t = 0.12
			_shoot()
		elif reserve > 0:
			reload_t = 1.6

func _shoot():
	var dir = -cam.basis.z + Vector3(randf_range(-0.02, 0.02), randf_range(-0.02, 0.02), 0)
	var r = _ray(cam.position, cam.position + dir.normalized() * 150.0, [player.get_rid()])
	if r and r.collider.has_meta("hp"):
		_hurt(r.collider, 25.0, true)

func _hurt(b, dmg: float, by_player: bool):
	if b.get_meta("dead"):
		return
	b.set_meta("hp", b.get_meta("hp") - dmg)
	if b.get_meta("hp") <= 0:
		b.set_meta("dead", true)
		b.rotation.x = PI / 2
		b.get_child(1).set_deferred("disabled", true)
		if by_player:
			kills += 1

func _update_bots(d):
	for b in bots:
		if b.get_meta("dead"):
			continue
		var to_p = player.position - b.position
		to_p.y = 0
		var dist = to_p.length()
		var dir = Vector3.ZERO
		var attacking = false
		if Vector2(b.position.x, b.position.z).length() > zone_r:
			dir = Vector3(-b.position.x, 0, -b.position.z).normalized()
			_hurt(b, 3.0 * d, false)
		elif dist < 20.0 and _los(b):
			attacking = true
			b.rotation.y = atan2(-to_p.x, -to_p.z)
			b.set_meta("shot", b.get_meta("shot") - d)
			if b.get_meta("shot") <= 0:
				b.set_meta("shot", 0.6)
				if randf() < 0.3:
					hp -= 8.0
		elif dist < 45.0:
			dir = to_p.normalized()
		else:
			var wp = b.get_meta("wp")
			var tw = wp - b.position
			tw.y = 0
			if tw.length() < 3.0 or b.get_slide_collision_count() > 0:
				b.set_meta("wp", Vector3(randf_range(-130, 130), 1.2, randf_range(-130, 130)))
			dir = tw.normalized()
		if dir != Vector3.ZERO:
			b.rotation.y = atan2(-dir.x, -dir.z)
		var bvy = -1.0 if b.is_on_floor() else b.velocity.y - 20.0 * d
		b.velocity = Vector3(0 if attacking else dir.x * 4.0, bvy, 0 if attacking else dir.z * 4.0)
		b.move_and_slide()

func _los(b) -> bool:
	var r = _ray(b.position + Vector3.UP, player.position + Vector3.UP, [b.get_rid()])
	return r.is_empty() or r.collider == player

func _update_cam():
	var cb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var head = player.position + Vector3(0, 1.6, 0)
	var want = head + cb * Vector3(0.6, 0.3, 4.0)
	var r = _ray(head, want, [player.get_rid()])
	if r:
		want = r.position + (head - want).normalized() * 0.2
	cam.position = want
	cam.basis = cb
