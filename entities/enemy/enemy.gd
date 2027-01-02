extends CharacterBody3D

const CRYSTAL_SCENE := preload("res://entities/loot/coin_pickup.tscn")
const PART_SCENE := preload("res://entities/loot/part_pickup.tscn")
const DEBUG_SHAPES := preload("res://systems/debug_shapes.gd")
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
	_health.max_health = int(stats.get("health", _health.max_health))
	_health.current = _health.max_health


func _physics_process(delta: float) -> void:
	_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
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
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	if not can_see_player(player):
		_windup_left = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0
		move_and_slide()
		return
	if _windup_left > 0.0:
		_windup_left -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0
		if distance > 0.05:
			rotation.y = atan2(to_player.x, to_player.z)
		move_and_slide()
		if _windup_left <= 0.0:
			_finish_windup(player, distance)
		return
	if can_see_player(player) and distance > 0.05:
		var direction := to_player.normalized()
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		rotation.y = atan2(direction.x, direction.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y = 0.0
	move_and_slide()
	if distance <= hit_range and _hit_cooldown <= 0.0 and player.has_method("receive_hit"):
		_start_windup()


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


func can_see_player(player: Node3D) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	if distance > detect_range:
		return false
	if GameManager.concealed:
		var notice := GameManager.class_float("conceal_notice_range", 1.6)
		if distance > notice:
			return false
	return true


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
