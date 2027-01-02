extends RefCounted
class_name WorldSenses

const LIGHT_GROUP := "perception_light"


static func perception_table() -> Dictionary:
	var enemies: Dictionary = BalanceData.load_all().get("enemies", {})
	var table: Variant = enemies.get("perception", {})
	if table is Dictionary:
		return table
	return {}


static func perception_float(key: String, fallback: float) -> float:
	var live: Dictionary = GameManager.enemy_stats("perception")
	if live.has(key):
		return float(live[key])
	var table := perception_table()
	if table.has(key):
		return float(table[key])
	return fallback


static func illumination_at(world: World3D, pos: Vector3) -> float:
	if world == null:
		return 1.0
	var value := 0.16
	var space := world.direct_space_state
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return 1.0
	for node in tree.get_nodes_in_group(LIGHT_GROUP):
		if node is OmniLight3D:
			var lamp := node as OmniLight3D
			if not lamp.visible or lamp.light_energy <= 0.0:
				continue
			var dist := lamp.global_position.distance_to(pos)
			var reach := maxf(lamp.omni_range, 0.1)
			if dist >= reach:
				continue
			var falloff := 1.0 - dist / reach
			value += lamp.light_energy * falloff * falloff
		elif node is DirectionalLight3D:
			var sun := node as DirectionalLight3D
			if not sun.visible or sun.light_energy <= 0.0:
				continue
			var toward_sun := sun.global_transform.basis.z
			var from := pos + Vector3(0.0, 0.4, 0.0)
			var query := PhysicsRayQueryParameters3D.create(from, from + toward_sun * 24.0)
			query.collision_mask = 1
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				value += sun.light_energy * 0.72
			else:
				value += sun.light_energy * 0.16
	if GameManager.debug_torch:
		value += 0.85
	return clampf(value, 0.0, 1.6)


static func light_range_mult(world: World3D, pos: Vector3) -> float:
	var light := illumination_at(world, pos)
	var dark_mult := perception_float("light_dark_range_mult", 0.42)
	var lit_mult := perception_float("light_lit_range_mult", 1.0)
	var torch_mult := perception_float("light_torch_range_mult", 1.28)
	if GameManager.debug_torch:
		return torch_mult
	if light >= 0.7:
		return lit_mult
	if light <= 0.28:
		return dark_mult
	var t := (light - 0.28) / 0.42
	return lerpf(dark_mult, lit_mult, t)


static func has_world_los(world: World3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> bool:
	if world == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	query.exclude = exclude
	var hit := world.direct_space_state.intersect_ray(query)
	return hit.is_empty()
