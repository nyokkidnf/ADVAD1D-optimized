extends Node
## Autoload: PortalPool
## Recycles spawn portals (portal_animation.tscn, pure VFX nothing waits on) instead of
## instantiate()/queue_free() on every ship/saw spawn, cutting allocation churn. Idle portals
## park hidden in a holder; pool_fire() rebuilds the pop-in/out tween so a reused portal
## replays it. acquire() defers the add (like the old call_deferred("add_child")) so a portal
## is never added from a physics callback, and arms the burst in that same deferred call.
const PORTAL_SCENES: Array[PackedScene] = [
	preload("res://Scenes/portal_animation.tscn"),
]
const PREWARM_PER_SCENE: int = 6

var _available: Dictionary = {}
var _holder: Node2D

func _ready() -> void:
	# Idle portals park here, hidden (AnimatedSprite2D draws whenever visible, so these must
	# be visible=false to stay out of sight between uses).
	# CanvasItem itself is abstract (4.7 rejects .new() on it), so the holder is a Node2D.
	_holder = Node2D.new()
	add_child(_holder)
	for scene in PORTAL_SCENES:
		var key: String = scene.resource_path
		var list: Array = []
		for i in PREWARM_PER_SCENE:
			var portal = scene.instantiate()
			portal.set("_pooled", true)
			portal.visible = false
			portal.set_meta(&"pool_key", key)
			_holder.add_child(portal)
			list.append(portal)
		_available[key] = list

## Puts a portal at "at" under "parent" and plays it. The add is deferred (never from a
## physics callback); the burst is armed in that same deferred call, the frame the enemy it
## sells is added, so portal and enemy appear together.
func acquire(scene: PackedScene, parent: Node, at: Vector2) -> Node:
	var key: String = scene.resource_path
	var portal = _take(key, scene)
	portal.set("_pooled", true)
	portal.visible = false
	portal.set_meta(&"pool_key", key)
	var p: Node = parent if is_instance_valid(parent) else _holder
	call_deferred("_spawn", portal, p, at)
	return portal

## Returns a portal to the pool (called by its script when the pop-out finishes).
func recycle(portal) -> void:
	if not is_instance_valid(portal):
		return
	call_deferred("_park", portal)

func _take(key: String, scene: PackedScene) -> Node:
	var list: Array = _available.get(key, [])
	while not list.is_empty():
		var portal = list.pop_back()
		if is_instance_valid(portal):
			return portal
	return scene.instantiate()

func _spawn(portal: Node, parent: Node, at: Vector2) -> void:
	if not is_instance_valid(portal):
		return
	var old: Node = portal.get_parent()
	if old != null:
		old.remove_child(portal)
	parent.add_child(portal)
	portal.visible = true
	portal.global_position = at
	portal.pool_fire()

func _park(portal) -> void:
	if not is_instance_valid(portal):
		return
	if portal.get_parent() == _holder:
		return
	var key: String = portal.get_meta(&"pool_key") if portal.has_meta(&"pool_key") else ""
	portal.visible = false
	var parent: Node = portal.get_parent()
	if parent != null:
		parent.remove_child(portal)
	_holder.add_child(portal)
	if key != "" and _available.has(key):
		var list: Array = _available[key]
		if not list.has(portal):
			list.append(portal)
