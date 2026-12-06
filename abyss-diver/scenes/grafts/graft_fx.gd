# res://scenes/grafts/graft_fx.gd
# The things grafts leave in the water: lightning arcs, stinging clouds, angler lures.
# Drawn procedurally, added under the fx_root. Damage goes through take_damage with
# Combat.source set, so the GraftSystem knows not to chain procs off its own effects.
class_name GraftFx
extends RefCounted

const ADDITIVE := preload("res://assets/fx/additive_unshaded.tres")


static func hit(enemy: Node2D, amount: float, source: StringName, dir := Vector2.ZERO, knock := 60.0) -> void:
	if not is_instance_valid(enemy) or not enemy.call(&"is_alive"):
		return
	var prev := Combat.source
	Combat.source = source
	enemy.call(&"take_damage", amount, dir, knock)
	Combat.source = prev


static func enemies_near(tree: SceneTree, at: Vector2, radius: float, exclude: Node = null, limit := 999) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var r2 := radius * radius
	for node in tree.get_nodes_in_group(&"enemies"):
		var e := node as Node2D
		if e == null or e == exclude or not e.is_visible_in_tree() or not e.call(&"is_alive"):
			continue
		if e.global_position.distance_squared_to(at) <= r2:
			out.append(e)
	if out.size() > limit:
		out.sort_custom(func(a: Node2D, b: Node2D) -> bool:
			return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
		out.resize(limit)
	return out


## Jagged bolt from a to b that flickers out in 0.15 s.
class Arc extends Node2D:
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var color := Color("73F2FF")
	var _life := 0.15
	var _pts := PackedVector2Array()

	func _ready() -> void:
		material = GraftFx.ADDITIVE
		z_index = 6
		_jag()

	func _jag() -> void:
		_pts.clear()
		var n := 7
		var side := (b - a).orthogonal().normalized()
		for i in n + 1:
			var k := float(i) / n
			var off := 0.0 if i == 0 or i == n else randf_range(-9.0, 9.0)
			_pts.append(a.lerp(b, k) + side * off)

	func _process(delta: float) -> void:
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
		if randf() < 0.5:
			_jag()
		queue_redraw()

	func _draw() -> void:
		var k := _life / 0.15
		draw_polyline(_pts, Color(color, 0.35 * k), 7.0)
		draw_polyline(_pts, Color(1, 1, 1, 0.9 * k), 2.0)


## Stinging cloud: damages everything inside every 0.3 s. Storm Bell clouds also arc.
class Cloud extends Node2D:
	var radius := 50.0
	var dps := 10.0
	var life := 2.6
	var storm := false
	var color := Color("C77DFF")
	static var count := 0
	var _tick := 0.0
	var _arc := 0.3
	var _t := 0.0

	func _ready() -> void:
		count += 1
		material = GraftFx.ADDITIVE
		z_index = -1

	func _exit_tree() -> void:
		count -= 1

	func _physics_process(delta: float) -> void:
		_t += delta
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.3
			for e in GraftFx.enemies_near(get_tree(), global_position, radius, null, 24):
				GraftFx.hit(e, dps * 0.3, &"cloud", Vector2.ZERO, 0.0)
		if storm:
			_arc -= delta
			if _arc <= 0.0:
				_arc = 0.55
				var near := GraftFx.enemies_near(get_tree(), global_position, radius * 2.2, null, 1)
				if not near.is_empty():
					GraftFx.hit(near[0], dps * 1.2, &"arc")
					var bolt := GraftFx.Arc.new()
					bolt.a = global_position
					bolt.b = near[0].global_position
					get_parent().add_child(bolt)
		queue_redraw()

	func _draw() -> void:
		var fade := clampf(life / 0.6, 0.0, 1.0) * clampf(_t / 0.25, 0.0, 1.0)
		for i in 5:
			var p := Vector2.from_angle(i * 1.3 + _t * 0.7) * radius * 0.35
			draw_circle(p, radius * (0.55 + 0.1 * sin(_t * 3.0 + i)), Color(color, 0.07 * fade))
		draw_circle(Vector2.ZERO, radius * 0.5, Color(color, 0.08 * fade))
		for i in 6:  # drifting stinging motes
			var q := Vector2.from_angle(i * 2.1 - _t * 1.5) * radius * (0.3 + 0.5 * fmod(i * 0.37 + _t * 0.3, 1.0))
			draw_rect(Rect2(q, Vector2(2, 2)), Color(1, 0.85, 1, 0.6 * fade))


## Angler lure: hangs in the water glowing, drags the crowd in, then bursts.
class Lure extends Node2D:
	var pull_time := 1.5
	var pull_radius := 260.0
	var pull_strength := 900.0
	var burst_radius := 110.0
	var damage := 40.0
	var on_burst: Callable
	var _t := 0.0
	var _done := false

	func _ready() -> void:
		material = GraftFx.ADDITIVE
		z_index = 4

	func _physics_process(delta: float) -> void:
		_t += delta
		if _done:
			if _t > pull_time + 0.35:
				queue_free()
			queue_redraw()
			return
		for e in GraftFx.enemies_near(get_tree(), global_position, pull_radius, null, 60):
			if e.has_method(&"push"):
				var to := global_position - e.global_position
				e.call(&"push", to.normalized() * pull_strength * delta * clampf(to.length() / 80.0, 0.3, 1.0))
		if _t >= pull_time:
			_done = true
			for e in GraftFx.enemies_near(get_tree(), global_position, burst_radius):
				GraftFx.hit(e, damage, &"lure", global_position.direction_to(e.global_position), 340.0)
			Sfx.play(&"boom", 1.3, -6.0)
			var cam := get_viewport().get_camera_2d()
			if cam and cam.has_method(&"shake"):
				cam.call(&"shake", 4.0, 0.12)
			if on_burst.is_valid():
				on_burst.call(global_position)
		queue_redraw()

	func _draw() -> void:
		var col := Color("FF7A8A")
		if _done:
			var k := (_t - pull_time) / 0.35
			draw_arc(Vector2.ZERO, burst_radius * (0.4 + 0.6 * k), 0, TAU, 40, Color(col, 0.7 * (1.0 - k)), 6.0)
			draw_circle(Vector2.ZERO, burst_radius * 0.6 * (1.0 - k), Color(1, 0.8, 0.7, 0.25 * (1.0 - k)))
			return
		var k := _t / pull_time
		var p := 0.7 + 0.3 * sin(_t * 14.0 * (0.4 + k))
		draw_circle(Vector2.ZERO, 40.0 * p, Color(col, 0.12))
		draw_circle(Vector2.ZERO, 14.0 + 6.0 * k, Color(col, 0.5 * p))
		draw_circle(Vector2.ZERO, 6.0, Color(1, 0.95, 0.85, 0.95))
		draw_arc(Vector2.ZERO, pull_radius * (1.0 - fmod(_t * 1.4, 1.0)), 0, TAU, 48, Color(col, 0.18), 2.0)
