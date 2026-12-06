# res://autoload/pool_manager.gd
# Generic node pool, keyed by PackedScene path.
#   prewarm(scene, count)   build nodes up front (do it during loading, not mid-run)
#   acquire(scene, parent)  get an active node under `parent`
#   release(node)           return it; safe to call from physics callbacks
# Pooled nodes may implement _on_acquired() and _on_released() to reset themselves.
extends Node

const META_KEY := &"_pool_key"
const META_ACTIVE := &"_pool_active"

var _free: Dictionary[String, Array] = {}
var _total: Dictionary[String, int] = {}
var _active: Dictionary[String, int] = {}
var _all: Dictionary[String, Array] = {}  # every node made, so dead ones can be pruned


func prewarm(scene: PackedScene, count: int) -> void:
	var key := scene.resource_path
	_ensure_key(key)
	_prune(key)
	while _total[key] < count:
		var node := _create(scene, key)
		_park(node)
		_free[key].append(node)


func acquire(scene: PackedScene, parent: Node) -> Node:
	var key := scene.resource_path
	_ensure_key(key)
	var node: Node = null
	while node == null and not _free[key].is_empty():
		var candidate: Variant = _free[key].pop_back()
		if is_instance_valid(candidate) and not (candidate as Node).is_queued_for_deletion():
			node = candidate
		else:
			_prune(key)  # nodes parked inside a scene that has since been freed
	if node == null:
		node = _create(scene, key)
	if node.get_parent() != parent:
		if node.get_parent() == null:
			parent.add_child(node)
		else:
			node.reparent(parent, false)
	node.process_mode = Node.PROCESS_MODE_INHERIT
	if node is CanvasItem:
		(node as CanvasItem).visible = true
	node.set_meta(META_ACTIVE, true)
	_active[key] += 1
	if node.has_method(&"_on_acquired"):
		node.call(&"_on_acquired")
	return node


func release(node: Node) -> void:
	if not is_instance_valid(node) or not node.get_meta(META_ACTIVE, false):
		return
	node.set_meta(META_ACTIVE, false)
	var key: String = node.get_meta(META_KEY)
	_active[key] -= 1
	if node.has_method(&"_on_released"):
		node.call(&"_on_released")
	# Deferred: releases often happen inside area_entered, where physics state is locked.
	_park_and_store.call_deferred(node, key)


func get_active_count(scene: PackedScene) -> int:
	return _active.get(scene.resource_path, 0)


func get_pool_size(scene: PackedScene) -> int:
	return _total.get(scene.resource_path, 0)


func _ensure_key(key: String) -> void:
	if not _free.has(key):
		_free[key] = []
		_all[key] = []
		_total[key] = 0
		_active[key] = 0


## Forget nodes that died with their scene (pooled nodes live under the run's
## containers, so changing scene frees them along with it).
func _prune(key: String) -> void:
	var alive := func(n: Variant) -> bool: return is_instance_valid(n) and not (n as Node).is_queued_for_deletion()
	_all[key] = _all[key].filter(alive)
	_free[key] = _free[key].filter(alive)
	_total[key] = _all[key].size()
	_active[key] = _all[key].filter(func(n: Node) -> bool: return n.get_meta(META_ACTIVE, false)).size()


func _create(scene: PackedScene, key: String) -> Node:
	var node := scene.instantiate()
	node.set_meta(META_KEY, key)
	node.set_meta(META_ACTIVE, false)
	_total[key] += 1
	_all[key].append(node)
	add_child(node)  # parked under the pool until first acquire
	return node


func _park(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).visible = false
	# DISABLED also removes CollisionObject2Ds from the physics space.
	node.process_mode = Node.PROCESS_MODE_DISABLED


func _park_and_store(node: Node, key: String) -> void:
	if not is_instance_valid(node) or node.get_meta(META_ACTIVE, false):
		return  # re-acquired before this deferred call ran
	_park(node)
	_free[key].append(node)
