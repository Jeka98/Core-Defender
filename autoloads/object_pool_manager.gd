extends Node

## Central pool for high-frequency nodes (projectiles, damage numbers, VFX, enemies).
## Poolable scenes should implement activate() and deactivate() to reset state.


## Inactive nodes keyed by PackedScene resource path (e.g. projectile.tscn).
var _pools: Dictionary[StringName, Array] = {}


## Returns a ready node from the pool or instantiates a new one.
## Optional [param before_activate] runs after instantiate, before activate() (e.g. configure).
func spawn(scene: PackedScene, position: Vector2, before_activate: Callable = Callable()) -> Node:
	assert(scene != null, "ObjectPoolManager.spawn: scene must not be null.")

	var pool_key: StringName = _get_pool_key(scene)
	var node: Node = _take_from_pool(pool_key)

	if node == null:
		node = scene.instantiate()
		node.set_meta(&"pool_key", pool_key)

	if before_activate.is_valid():
		before_activate.call(node)

	var parent: Node = _get_spawn_parent()
	_activate_node(node, position, parent)
	return node


## Returns a pooled node to its pool. Deferred to avoid physics callback errors.
func recycle(node: Node) -> void:
	if node == null:
		return

	if not is_instance_valid(node):
		return

	if not node.has_meta(&"pool_key"):
		push_warning(
			"ObjectPoolManager.recycle: '%s' was not spawned by the pool — queue_free()."
			% node.name
		)
		node.queue_free()
		return

	call_deferred("_finish_recycle", node)


## Pre-creates [count] inactive instances for a scene (optional warmup).
func prewarm(scene: PackedScene, count: int) -> void:
	assert(scene != null, "ObjectPoolManager.prewarm: scene must not be null.")
	if count <= 0:
		return

	var pool_key: StringName = _get_pool_key(scene)
	var pool: Array = _ensure_pool(pool_key)

	for _i: int in count:
		var node: Node = scene.instantiate()
		node.set_meta(&"pool_key", pool_key)
		add_child(node)
		_deactivate_node(node)
		pool.append(node)


## Number of inactive instances waiting in a pool.
func get_pool_size(scene: PackedScene) -> int:
	var pool_key: StringName = _get_pool_key(scene)
	if not _pools.has(pool_key):
		return 0
	return _pools[pool_key].size()


func _finish_recycle(node: Node) -> void:
	if not is_instance_valid(node):
		return

	var pool_key: StringName = node.get_meta(&"pool_key") as StringName
	_deactivate_node(node)
	_reparent_to_pool_holder(node)
	_ensure_pool(pool_key).append(node)


func _take_from_pool(pool_key: StringName) -> Node:
	var pool: Array = _ensure_pool(pool_key)

	while not pool.is_empty():
		var node: Variant = pool.pop_back()
		if node is Node and is_instance_valid(node):
			return node as Node

	return null


func _activate_node(node: Node, position: Vector2, parent: Node) -> void:
	_reparent(node, parent)

	if node is Node2D:
		(node as Node2D).global_position = position

	node.process_mode = Node.PROCESS_MODE_INHERIT

	if node is CanvasItem:
		(node as CanvasItem).visible = true

	if node.has_method("activate"):
		node.call("activate")


func _deactivate_node(node: Node) -> void:
	if node.has_method("deactivate"):
		node.call("deactivate")

	node.process_mode = Node.PROCESS_MODE_DISABLED

	if node is CanvasItem:
		(node as CanvasItem).visible = false


func _reparent(node: Node, new_parent: Node) -> void:
	if node.get_parent() == new_parent:
		return

	if node.get_parent() != null:
		node.get_parent().remove_child(node)

	new_parent.add_child(node)


func _reparent_to_pool_holder(node: Node) -> void:
	_reparent(node, self)


func _ensure_pool(pool_key: StringName) -> Array:
	if not _pools.has(pool_key):
		_pools[pool_key] = []
	return _pools[pool_key]


func _get_pool_key(scene: PackedScene) -> StringName:
	return StringName(scene.resource_path)


func _get_spawn_parent() -> Node:
	var tree: SceneTree = get_tree()
	if tree.current_scene != null:
		return tree.current_scene
	return self
