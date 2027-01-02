extends CharacterBody3D

const CRYSTAL_SCENE := preload("res://entities/loot/coin_pickup.tscn")
const PART_SCENE := preload("res://entities/loot/part_pickup.tscn")
const DEBUG_SHAPES := preload("res://systems/debug_shapes.gd")
const PHASE_SHADER := preload("res://entities/player/phase_afterimage.gdshader")
const FLASH_TIME := 0.08
const KNOCKBACK_TIME := 0.18
const KNOCKBACK_SPEED := 7.5

@export var enemy_kind: String = "chaser"
@export var speed: float = 2.6
@export var detect_range: float = 12.0
@export var hit_range: float = 1.3
@export var hit_cooldown: float = 0.9
@export var hit_damage: int = 10
@export var crystal_drop: int = 3
@export var part_id: String = "chaser"
@export var windup_time: float = 0.28
@export var knockback_scale: float = 1.0
@export var duty: String = "post"
@export var patrol_points: PackedVector3Array = PackedVector3Array()

@onready var _health: Health = $Health
@onready var _mesh: MeshInstance3D = $Mesh

var _hit_cooldown: float = 0.0
var _windup_left: float = 0.0
var _knockback_left: float = 0.0
var _knockback_dir: Vector3 = Vector3.ZERO
var _flash_left: float = 0.0
var _mat: StandardMaterial3D
var _health_revealed: bool = false
var _health_display: Node3D
var _health_label: Label3D
var _health_fill: MeshInstance3D
var _debug_hurtbox: MeshInstance3D
var _mesh_rest_position: Vector3 = Vector3.ZERO
var _pose_tween: Tween
var defense: int = 0
var _stun_left: float = 0.0
var _bleed_stacks: int = 0
var _bleed_tick_left: float = 0.0
var _bleed_time_left: float = 0.0
var _bleed_damage: int = 10
var _bleed_label: Label3D

var sense: String = "vision"
var view_angle: float = 72.0
var _state: String = "calm"
var _suspicion: float = 0.0
var _alert_left: float = 0.0
var _last_known: Vector3 = Vector3.ZERO
var _has_last_known: bool = false
var _search_left: float = 0.0
var _search_points: Array[Vector3] = []
var _search_index: int = 0
var _search_pause: float = 0.0
var _patrol_index: int = 0
var _ambush: bool = false
var _nav: NavigationAgent3D
var _debug_root: Node3D
var _state_label: Label3D
var _ghost: MeshInstance3D
var _last_marker: MeshInstance3D
var _ray_debug: Array[MeshInstance3D] = []
var _cover_weight: float = 0.0
var _ray_hits: Array[bool] = [false, false, false]


func _ready() -> void:
	add_to_group("enemies")
	scale = Vector3.ONE
	_mesh_rest_position = _mesh.position
	_apply_balance()
	_own_mesh_material()
	_build_health_display()
	_health.died.connect(_on_died)
	_health.damaged.connect(_on_damaged)
	_setup_debug_hurtbox()
	_setup_nav()
	_setup_perception_debug()
	if enemy_kind == "mimic":
		start_ambush()


func start_ambush() -> void:
	_ambush = true
	_state = "chase"
	_suspicion = 1.0
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		_remember(player.global_position)


func hear_noise(at: Vector3, radius: float) -> void:
	if _health.is_dead() or radius <= 0.0:
		return
	var dist := global_position.distance_to(at)
	var hear_radius := radius
	var los := WorldSenses.has_world_los(
		get_world_3d(),
		global_position + Vector3(0.0, _eye_height(), 0.0),
		at + Vector3(0.0, 0.9, 0.0),
		[get_rid()]
	)
	if sense == "echo":
		if GameManager.player_gait == "idle" or GameManager.player_gait == "sneak":
			hear_radius *= WorldSenses.perception_float("echo_still_mult", 0.28)
	elif not los:
		hear_radius *= WorldSenses.perception_float("hear_wall_mult", 0.52)
	if dist > hear_radius:
		return
	_remember(at)
	if _state == "chase":
		return
	_suspicion = minf(_suspicion + 0.45, 1.0)
	if _suspicion >= 1.0 or dist <= hit_range + 0.4:
		_enter_chase()
	elif _state == "calm" or _state == "alert":
		_state = "suspect"


func _apply_balance() -> void:
	var stats: Dictionary = GameManager.enemy_stats(enemy_kind)
	if stats.is_empty():
		return
	speed = float(stats.get("speed", speed))
	detect_range = float(stats.get("detect_range", detect_range))
	hit_range = float(stats.get("hit_range", hit_range))
	hit_cooldown = float(stats.get("hit_cooldown", hit_cooldown))
	hit_damage = int(stats.get("damage", hit_damage))
	crystal_drop = int(stats.get("crystals", stats.get("coins", crystal_drop)))
	part_id = str(stats.get("part", enemy_kind))
	windup_time = float(stats.get("windup", windup_time))
	knockback_scale = float(stats.get("knockback", knockback_scale))
	sense = str(stats.get("sense", "vision"))
	view_angle = float(stats.get("view_angle", WorldSenses.perception_float("view_angle", 72.0)))
	_health.max_health = int(stats.get("health", _health.max_health))
	_health.current = _health.max_health


func _physics_process(delta: float) -> void:
	_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
	_alert_left = maxf(_alert_left - delta, 0.0)
	_update_flash(delta)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or _health.is_dead() or GameManager.is_dead:
		velocity = Vector3.ZERO
		return
	_update_bleed(delta)
	if _knockback_left > 0.0:
		_knockback_left -= delta
		if _stun_left > 0.0:
			_stun_left -= delta
		velocity.x = _knockback_dir.x * KNOCKBACK_SPEED * knockback_scale * GameManager.class_float("knockback_mult", 1.0)
		velocity.z = _knockback_dir.z * KNOCKBACK_SPEED * knockback_scale * GameManager.class_float("knockback_mult", 1.0)
		velocity.y = 0.0
		move_and_slide()
		return
	if _stun_left > 0.0:
		_stun_left -= delta
		velocity = Vector3.ZERO
		move_and_slide()
		return
	_update_perception(player, delta)
	_update_state(player, delta)


func can_see_player(player: Node3D) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	if sense != "spirit" and GameManager.concealed:
		var notice := GameManager.class_float("conceal_notice_range", 1.6)
		if distance > notice:
			return false
	if sense == "spirit":
		return distance <= WorldSenses.perception_float("spirit_range", 4.5)
	_cover_weight = _sample_cover(player)
	if _cover_weight <= 0.001:
		return false
	var range := _sight_range(player) * _cover_weight
	if distance > range:
		return false
	if distance <= WorldSenses.perception_float("rear_radius", 2.4):
		return true
	if sense == "echo":
		if GameManager.player_gait == "idle" or GameManager.player_gait == "sneak":
			range *= 0.45
			if distance > range:
				return false
		return _in_view_cone(to_player) or distance <= WorldSenses.perception_float("rear_radius", 2.4)
	return _in_view_cone(to_player)


func perception_state() -> String:
	return _state


func suspicion() -> float:
	return _suspicion


func is_stunned() -> bool:
	return _stun_left > 0.0


func bleed_stacks() -> int:
	return _bleed_stacks


func push_from(origin: Vector3) -> void:
	var away := global_position - origin
	away.y = 0.0
	if away.length() < 0.05:
		away = global_transform.basis.z
		away.y = 0.0
	_knockback_dir = away.normalized()
	_knockback_left = KNOCKBACK_TIME
	_windup_left = 0.0


func receive_hit(amount: int, pierce: bool = false) -> void:
	if _health.is_dead() or amount <= 0:
		return
	var incoming := amount
	if not pierce:
		incoming = maxi(amount - defense, 0)
	if incoming <= 0:
		return
	var before := _health.current
	_health.apply_damage(incoming)
	var dealt := before - _health.current
	if dealt > 0:
		GameManager.end_conceal()
		_reveal_health()
		_spawn_damage_number(dealt)
		_apply_knockback()
		_apply_class_hit_effects()
		_tween_pose(Vector3(1.1, 0.86, 0.94), 0.3, _mesh_rest_position + Vector3(0.0, 0.0, 0.12), 0.06)
		_schedule_pose_restore()
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player:
			_remember(player.global_position)
			_enter_chase()


func _update_perception(player: Node3D, delta: float) -> void:
	var seen := can_see_player(player)
	if _ambush:
		_remember(player.global_position)
		if seen or not GameManager.concealed:
			_enter_chase()
			return
		_ambush = false
	if seen:
		_remember(player.global_position)
		var dist := global_position.distance_to(player.global_position)
		var rise := WorldSenses.perception_float("suspicion_rise", 1.8)
		if dist < detect_range * 0.45:
			rise *= WorldSenses.perception_float("suspicion_close_mult", 2.4)
		if _alert_left > 0.0:
			rise *= WorldSenses.perception_float("alert_suspicion_mult", 1.55)
		_suspicion = minf(_suspicion + rise * delta, 1.0)
		if _suspicion >= 1.0:
			_enter_chase()
		elif _state == "calm" or _state == "alert":
			_state = "suspect"
		return
	_suspicion = maxf(_suspicion - WorldSenses.perception_float("suspicion_decay", 0.65) * delta, 0.0)
	if _state == "chase":
		_state = "last_known"
		_windup_left = 0.0
	elif _state == "suspect" and _suspicion <= 0.0:
		_state = "alert" if _alert_left > 0.0 else "calm"


func _update_state(player: Node3D, delta: float) -> void:
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	match _state:
		"chase":
			_chase(player, distance)
		"last_known":
			_go_last_known()
		"search":
			_search(delta)
		"suspect":
			_face_point(_last_known if _has_last_known else player.global_position)
			_stop()
		"calm", "alert":
			_idle_duty(delta)
		_:
			_stop()


func _chase(player: Node3D, distance: float) -> void:
	if _windup_left > 0.0:
		_windup_left -= get_physics_process_delta_time()
		_stop()
		if distance > 0.05:
			_face_point(player.global_position)
		if _windup_left <= 0.0:
			_finish_windup(player, distance)
		return
	if distance > 0.05:
		_move_toward(player.global_position)
	else:
		_stop()
	if distance <= hit_range and _hit_cooldown <= 0.0 and player.has_method("receive_hit"):
		_start_windup()


func _go_last_known() -> void:
	if not _has_last_known:
		_begin_search()
		return
	if global_position.distance_to(_last_known) <= 0.85:
		_begin_search()
		return
	_move_toward(_last_known)


func _begin_search() -> void:
	_state = "search"
	_search_left = WorldSenses.perception_float("search_time", 6.5)
	_search_pause = 0.0
	_search_index = 0
	_search_points.clear()
	var count := int(WorldSenses.perception_float("search_points", 4.0))
	count = clampi(count, 3, 4)
	var radius := WorldSenses.perception_float("search_radius", 4.2)
	var origin := _last_known if _has_last_known else global_position
	for i in count:
		var angle := TAU * float(i) / float(count) + 0.4
		_search_points.append(origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))


func _search(delta: float) -> void:
	_search_left -= delta
	if _search_left <= 0.0 or _search_points.is_empty():
		_give_up()
		return
	if _search_pause > 0.0:
		_search_pause -= delta
		_stop()
		return
	var target := _search_points[_search_index]
	if global_position.distance_to(target) <= 0.8:
		_search_pause = WorldSenses.perception_float("search_pause", 0.7)
		_search_index = (_search_index + 1) % _search_points.size()
		_stop()
		return
	_move_toward(target)


func _give_up() -> void:
	_state = "alert"
	_alert_left = WorldSenses.perception_float("alert_time", 8.0)
	_suspicion = 0.0
	_has_last_known = false
	_stop()


func _idle_duty(_delta: float) -> void:
	if duty == "patrol" and patrol_points.size() > 0:
		var target := patrol_points[_patrol_index]
		if global_position.distance_to(target) <= 0.7:
			_patrol_index = (_patrol_index + 1) % patrol_points.size()
			target = patrol_points[_patrol_index]
		_move_toward(target)
		return
	_stop()


func _enter_chase() -> void:
	_state = "chase"
	_suspicion = 1.0
	_ambush = false


func _remember(pos: Vector3) -> void:
	_last_known = pos
	_has_last_known = true


func _sight_range(player: Node3D) -> float:
	var range := detect_range
	if _alert_left > 0.0:
		range *= WorldSenses.perception_float("alert_range_mult", 1.12)
	if sense == "echo":
		return range
	return range * WorldSenses.light_range_mult(get_world_3d(), player.global_position + Vector3(0.0, 0.9, 0.0))


func _sample_cover(player: Node3D) -> float:
	var eye := global_position + Vector3(0.0, _eye_height(), 0.0)
	var heights := [
		WorldSenses.perception_float("sight_head", 1.48),
		WorldSenses.perception_float("sight_chest", 0.95),
		WorldSenses.perception_float("sight_legs", 0.32),
	]
	var weights := [
		WorldSenses.perception_float("cover_head", 0.5),
		WorldSenses.perception_float("cover_chest", 0.3),
		WorldSenses.perception_float("cover_legs", 0.2),
	]
	var exclude: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	var weight := 0.0
	for i in 3:
		var target := player.global_position + Vector3(0.0, heights[i], 0.0)
		var clear := WorldSenses.has_world_los(get_world_3d(), eye, target, exclude)
		_ray_hits[i] = clear
		if clear:
			weight += weights[i]
	return weight


func _in_view_cone(to_player: Vector3) -> bool:
	if to_player.length() < 0.05:
		return true
	var forward := global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.05:
		forward = Vector3.BACK
	forward = forward.normalized()
	var angle := rad_to_deg(forward.angle_to(to_player.normalized()))
	var half := view_angle * 0.5
	if _alert_left > 0.0:
		half += WorldSenses.perception_float("alert_angle_bonus", 22.0) * 0.5
	return angle <= half


func _eye_height() -> float:
	return WorldSenses.perception_float("eye_height", 1.35)


func _setup_nav() -> void:
	_nav = NavigationAgent3D.new()
	_nav.name = "NavigationAgent3D"
	_nav.path_desired_distance = 0.55
	_nav.target_desired_distance = 0.7
	_nav.radius = 0.45
	add_child(_nav)


func _move_toward(target: Vector3) -> void:
	var dir := Vector3.ZERO
	if _nav:
		_nav.target_position = target
		var next := _nav.get_next_path_position()
		dir = next - global_position
		dir.y = 0.0
	if dir.length() < 0.05:
		dir = target - global_position
		dir.y = 0.0
	if dir.length() < 0.05:
		_stop()
		return
	dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = 0.0
	rotation.y = atan2(dir.x, dir.z)
	move_and_slide()


func _face_point(point: Vector3) -> void:
	var to := point - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return
	rotation.y = atan2(to.x, to.z)


func _stop() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = 0.0
	move_and_slide()


func _start_windup() -> void:
	_windup_left = windup_time
	_tween_pose(Vector3(1.16, 0.78, 1.08), 0.34, _mesh_rest_position + Vector3(0.0, 0.0, 0.1), windup_time * 0.7)


func _finish_windup(player: Node3D, distance: float) -> void:
	_hit_cooldown = hit_cooldown
	_tween_pose(Vector3(0.9, 1.05, 1.22), -0.22, _mesh_rest_position + Vector3(0.0, 0.0, -0.12), 0.08)
	if distance <= hit_range + 0.25 and player.has_method("receive_hit"):
		player.receive_hit(hit_damage, GameManager.enemy_title(enemy_kind))
	var tween := create_tween()
	tween.tween_interval(0.1)
	tween.tween_callback(_restore_pose)


func _process(_delta: float) -> void:
	_face_health_display()
	_update_perception_debug()


func _setup_perception_debug() -> void:
	if not OS.is_debug_build():
		return
	_debug_root = Node3D.new()
	_debug_root.name = "PerceptionDebug"
	_debug_root.top_level = true
	add_child(_debug_root)
	_state_label = Label3D.new()
	_state_label.name = "StateLabel"
	_state_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_state_label.font_size = 28
	_state_label.modulate = Color(0.95, 0.92, 0.7)
	_state_label.no_depth_test = true
	_state_label.position = Vector3(0.0, _display_height() + 0.42, 0.0)
	add_child(_state_label)
	_last_marker = MeshInstance3D.new()
	_last_marker.name = "LastKnownMarker"
	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.16
	marker_mesh.height = 0.32
	_last_marker.mesh = marker_mesh
	_last_marker.material_override = DEBUG_SHAPES.make_material(Color(1.0, 0.82, 0.2, 0.85))
	_last_marker.top_level = true
	add_child(_last_marker)
	_ghost = MeshInstance3D.new()
	_ghost.name = "LastKnownGhost"
	var ghost_mesh := CapsuleMesh.new()
	ghost_mesh.radius = 0.4
	ghost_mesh.height = 1.6
	_ghost.mesh = ghost_mesh
	var ghost_mat := ShaderMaterial.new()
	ghost_mat.shader = PHASE_SHADER
	ghost_mat.set_shader_parameter("tint", Color(0.85, 0.22, 0.2, 0.38))
	ghost_mat.set_shader_parameter("rim_color", Color(1.0, 0.7, 0.55, 1.0))
	ghost_mat.set_shader_parameter("fade", 0.85)
	_ghost.material_override = ghost_mat
	_ghost.top_level = true
	add_child(_ghost)
	for i in 3:
		var ray := MeshInstance3D.new()
		ray.name = "SightRay%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.04, 0.04, 1.0)
		ray.mesh = box
		ray.material_override = DEBUG_SHAPES.make_material(Color(0.2, 0.95, 0.35, 0.8))
		ray.top_level = true
		add_child(ray)
		_ray_debug.append(ray)
	GameManager.debug_perception_changed.connect(_on_perception_debug_changed)
	_on_perception_debug_changed(GameManager.debug_perception_visible)


func _on_perception_debug_changed(enabled: bool) -> void:
	if _state_label:
		_state_label.visible = enabled
	if _last_marker:
		_last_marker.visible = enabled and _has_last_known
	if _ghost:
		_ghost.visible = enabled and _has_last_known
	for ray in _ray_debug:
		ray.visible = enabled
	if _debug_root:
		_debug_root.visible = enabled


func _update_perception_debug() -> void:
	if not OS.is_debug_build() or not GameManager.debug_perception_visible:
		return
	if _state_label:
		_state_label.text = "%s  %.0f%%" % [_state_title(), _suspicion * 100.0]
	if _last_marker:
		_last_marker.visible = _has_last_known
		if _has_last_known:
			_last_marker.global_position = _last_known + Vector3(0.0, 0.2, 0.0)
	if _ghost:
		_ghost.visible = _has_last_known
		if _has_last_known:
			_ghost.global_position = _last_known + Vector3(0.0, 0.8, 0.0)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		_sample_cover(player)
		var eye := global_position + Vector3(0.0, _eye_height(), 0.0)
		var heights := [
			WorldSenses.perception_float("sight_head", 1.48),
			WorldSenses.perception_float("sight_chest", 0.95),
			WorldSenses.perception_float("sight_legs", 0.32),
		]
		for i in _ray_debug.size():
			_place_ray(_ray_debug[i], eye, player.global_position + Vector3(0.0, heights[i], 0.0), _ray_hits[i])
	_draw_cone()
	_draw_search_route()


func _state_title() -> String:
	match _state:
		"calm":
			return "спокоен"
		"suspect":
			return "подозревает"
		"chase":
			return "преследует"
		"last_known":
			return "к точке"
		"search":
			return "ищет"
		"alert":
			return "настороже"
		_:
			return _state


func _place_ray(ray: MeshInstance3D, from: Vector3, to: Vector3, clear: bool) -> void:
	var delta := to - from
	var length := delta.length()
	if length < 0.05:
		ray.visible = false
		return
	ray.visible = true
	ray.global_position = from + delta * 0.5
	ray.look_at(to, Vector3.UP)
	ray.scale = Vector3(1.0, 1.0, length)
	var mat := ray.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color = Color(0.2, 0.95, 0.35, 0.85) if clear else Color(0.95, 0.2, 0.18, 0.85)


func _draw_cone() -> void:
	if _debug_root == null:
		return
	for child in _debug_root.get_children():
		child.queue_free()
	var range := detect_range
	var half := deg_to_rad(view_angle * 0.5)
	if _alert_left > 0.0:
		half += deg_to_rad(WorldSenses.perception_float("alert_angle_bonus", 22.0) * 0.5)
	var origin := global_position + Vector3(0.0, 0.08, 0.0)
	var forward := global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.05:
		forward = Vector3.BACK
	forward = forward.normalized()
	var left := forward.rotated(Vector3.UP, half)
	var right := forward.rotated(Vector3.UP, -half)
	_add_debug_line(origin, origin + left * range, Color(0.25, 0.9, 0.4, 0.7))
	_add_debug_line(origin, origin + right * range, Color(0.25, 0.9, 0.4, 0.7))
	_add_debug_line(origin + left * range, origin + right * range, Color(0.25, 0.9, 0.4, 0.45))
	var rear := WorldSenses.perception_float("rear_radius", 2.4)
	_add_debug_line(origin + Vector3(rear, 0.0, 0.0), origin + Vector3(-rear, 0.0, 0.0), Color(0.4, 0.7, 1.0, 0.45))


func _draw_search_route() -> void:
	if _search_points.is_empty() or not _has_last_known:
		return
	var prev := _last_known + Vector3(0.0, 0.12, 0.0)
	for point in _search_points:
		var next := point + Vector3(0.0, 0.12, 0.0)
		_add_debug_line(prev, next, Color(1.0, 0.75, 0.2, 0.7))
		prev = next


func _add_debug_line(from: Vector3, to: Vector3, color: Color) -> void:
	if _debug_root == null:
		return
	var ray := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.035, 0.035, 1.0)
	ray.mesh = box
	ray.material_override = DEBUG_SHAPES.make_material(color)
	_debug_root.add_child(ray)
	var delta := to - from
	var length := maxf(delta.length(), 0.05)
	ray.global_position = from + delta * 0.5
	if delta.length() > 0.05:
		ray.look_at(to, Vector3.UP)
	ray.scale = Vector3(1.0, 1.0, length)


func _apply_class_hit_effects() -> void:
	var stun := GameManager.class_float("stun_time", 0.0)
	if stun > 0.0:
		_stun_left = maxf(_stun_left, stun)
		_windup_left = 0.0
	if GameManager.class_id == "rogue":
		var max_stacks := GameManager.class_int("bleed_stacks_max", 3)
		_bleed_stacks = mini(_bleed_stacks + 1, max_stacks)
		_bleed_damage = GameManager.class_int("bleed_damage", 10)
		_bleed_tick_left = GameManager.class_float("bleed_tick", 1.0)
		_bleed_time_left = GameManager.class_float("bleed_time", 3.0)
		_refresh_bleed_label()


func _update_bleed(delta: float) -> void:
	if _bleed_stacks <= 0:
		return
	_bleed_time_left -= delta
	_bleed_tick_left -= delta
	if _bleed_time_left <= 0.0:
		_bleed_stacks = 0
		_refresh_bleed_label()
		return
	if _bleed_tick_left > 0.0:
		return
	_bleed_tick_left = GameManager.class_float("bleed_tick", 1.0)
	var tick := _bleed_damage * _bleed_stacks
	if tick > 0 and not _health.is_dead():
		_health.apply_damage(tick)
		_reveal_health()
		_spawn_damage_number(tick)


func _apply_knockback() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	push_from(player.global_position)


func _refresh_bleed_label() -> void:
	if _bleed_stacks <= 0:
		if _bleed_label:
			_bleed_label.visible = false
		return
	if _bleed_label == null:
		_bleed_label = Label3D.new()
		_bleed_label.name = "BleedLabel"
		_bleed_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bleed_label.font_size = 36
		_bleed_label.modulate = Color(0.85, 0.15, 0.18)
		_bleed_label.position = Vector3(0.0, _display_height() + 0.28, 0.0)
		_bleed_label.no_depth_test = true
		add_child(_bleed_label)
	_bleed_label.visible = true
	_bleed_label.text = "Кровь %d" % _bleed_stacks


func kill_now() -> void:
	_health.apply_damage(_health.current)


func _on_damaged(current: int, maximum: int) -> void:
	_flash_left = FLASH_TIME
	_set_flash(true)
	if _health_revealed:
		_refresh_health_display(current, maximum)


func _on_died() -> void:
	GameManager.note_enemy_killed()
	_drop_coins()
	queue_free()


func _drop_coins() -> void:
	var pickup := CRYSTAL_SCENE.instantiate() as Area3D
	pickup.set("amount", crystal_drop)
	get_parent().add_child(pickup)
	pickup.global_position = global_position
	if part_id == "":
		return
	var part := PART_SCENE.instantiate() as Area3D
	part.set("part_id", part_id)
	part.set("amount", 1)
	get_parent().add_child(part)
	part.global_position = global_position + Vector3(0.45, 0.0, 0.0)


func _setup_debug_hurtbox() -> void:
	if not OS.is_debug_build():
		return
	var shape := get_node_or_null("Hurtbox/CollisionShape3D") as CollisionShape3D
	_debug_hurtbox = DEBUG_SHAPES.attach_collision_debug(shape, Color(0.2, 0.85, 1.0, 0.22), "DebugHitShape")
	GameManager.debug_dirs_changed.connect(_on_debug_dirs_changed)
	_on_debug_dirs_changed(GameManager.debug_dirs_visible)


func _on_debug_dirs_changed(enabled: bool) -> void:
	if _debug_hurtbox:
		_debug_hurtbox.visible = enabled


func _own_mesh_material() -> void:
	var source := _mesh.get_active_material(0)
	if source == null:
		return
	_mat = source.duplicate() as StandardMaterial3D
	if _mat == null:
		return
	_mat.emission_enabled = false
	_mesh.material_override = _mat


func _update_flash(delta: float) -> void:
	if _mat == null or _flash_left <= 0.0:
		return
	_flash_left -= delta
	_set_flash(_flash_left > 0.0)


func _set_flash(enabled: bool) -> void:
	if _mat == null:
		return
	_mat.emission_enabled = enabled
	_mat.emission = Color(1.0, 1.0, 1.0)


func _tween_pose(pose_scale: Vector3, rot_x: float, local_position: Vector3, duration: float) -> void:
	if _pose_tween and _pose_tween.is_valid():
		_pose_tween.kill()
	_pose_tween = create_tween()
	_pose_tween.set_parallel(true)
	_pose_tween.tween_property(_mesh, "scale", pose_scale, maxf(duration, 0.04))
	_pose_tween.tween_property(_mesh, "rotation:x", rot_x, maxf(duration, 0.04))
	_pose_tween.tween_property(_mesh, "position", local_position, maxf(duration, 0.04))


func _schedule_pose_restore() -> void:
	var timer := get_tree().create_timer(0.18)
	timer.timeout.connect(_restore_pose_if_alive)


func _restore_pose_if_alive() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if _health.is_dead():
		return
	_restore_pose()


func _restore_pose() -> void:
	if not is_instance_valid(_mesh):
		return
	_tween_pose(Vector3.ONE, 0.0, _mesh_rest_position, 0.1)


func _build_health_display() -> void:
	_health_display = Node3D.new()
	_health_display.name = "HealthDisplay"
	_health_display.visible = false
	_health_display.position = Vector3(0.0, _display_height(), 0.0)
	add_child(_health_display)

	var back := MeshInstance3D.new()
	back.name = "HealthBack"
	var back_mesh := QuadMesh.new()
	back_mesh.size = Vector2(0.86, 0.1)
	back.mesh = back_mesh
	back.material_override = _bar_material(Color(0.08, 0.06, 0.07, 0.9))
	_health_display.add_child(back)

	_health_fill = MeshInstance3D.new()
	_health_fill.name = "HealthFill"
	var fill_mesh := QuadMesh.new()
	fill_mesh.size = Vector2(0.8, 0.07)
	_health_fill.mesh = fill_mesh
	_health_fill.material_override = _bar_material(Color(0.86, 0.22, 0.2, 1.0))
	_health_fill.position = Vector3(0.0, 0.0, 0.01)
	_health_display.add_child(_health_fill)

	_health_label = Label3D.new()
	_health_label.name = "HealthLabel"
	_health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_health_label.font_size = 42
	_health_label.outline_size = 10
	_health_label.modulate = Color(1.0, 0.95, 0.9)
	_health_label.position = Vector3(0.0, 0.18, 0.0)
	_health_label.no_depth_test = true
	_health_display.add_child(_health_label)
	_refresh_health_display(_health.current, _health.max_health)


func _bar_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	return mat


func _display_height() -> float:
	var aabb := _mesh.get_aabb()
	return _mesh.position.y + aabb.position.y + aabb.size.y + 0.22


func _reveal_health() -> void:
	_health_revealed = true
	if _health_display:
		_health_display.visible = true
	_refresh_health_display(_health.current, _health.max_health)


func _refresh_health_display(current: int, maximum: int) -> void:
	if _health_label:
		_health_label.text = "%d / %d" % [current, maximum]
	if _health_fill == null:
		return
	var ratio := 0.0 if maximum <= 0 else clampf(float(current) / float(maximum), 0.0, 1.0)
	_health_fill.scale.x = maxf(ratio, 0.001)
	_health_fill.position.x = -0.4 * (1.0 - ratio)


func _face_health_display() -> void:
	if _health_display == null or not _health_display.visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var target := camera.global_position
	target.y = _health_display.global_position.y
	if _health_display.global_position.distance_to(target) < 0.05:
		return
	_health_display.look_at(target, Vector3.UP)


func _spawn_damage_number(amount: int) -> void:
	var host := get_parent()
	if host == null:
		return
	var label := Label3D.new()
	label.name = "DamageNumber"
	label.text = str(amount)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 56
	label.outline_size = 12
	label.modulate = Color(1.0, 0.92, 0.35)
	label.no_depth_test = true
	host.add_child(label)
	label.global_position = global_position + Vector3(randf_range(-0.18, 0.18), _display_height() + 0.15, 0.0)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position:y", label.global_position.y + 0.7, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.65).set_delay(0.12)
	tween.chain().tween_callback(label.queue_free)
