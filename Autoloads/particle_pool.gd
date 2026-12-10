extends Node
## Autoload: ParticlePool
## Recycles the transient explosion and impact particle bursts (pure VFX) instead of
## instantiate()/queue_free() on every kill and wall hit, cutting allocation and GPU-buffer
## churn (the frame hitches on weak hardware). Nothing awaits these bursts, so recycling is
## safe; sounds (awaited for the ship/saw/boss death timing) and the shield/dash/powerup
## bursts are left alone. A burst recycles itself only when it was acquired here (its script
## checks _pooled); the same scene used as a persistent child still auto-plays and frees.

const PREWARM_PER_SCENE: int = 8
const BURST_SCENES: Array[PackedScene] = [
	preload("res://Scenes/Particles/enemy_ship_exp_particles.tscn"),
	preload("res://Scenes/Particles/saw_particles.tscn"),
	preload("res://Scenes/Particles/particles.tscn"),
	preload("res://Scenes/Particles/laser_particles.tscn"),
	preload("res://Scenes/Particles/enemy_ship_particles.tscn"),
	preload("res://Scenes/Particles/dash_particles.tscn"),
]

var _available: Dictionary = {}
var _holder: Node2D

func _ready() -> void:
	# Idle bursts park here: emitting is off, so nothing draws, but the buffers stay warm.
	# CanvasItem itself is abstract (4.7 rejects .new() on it), so the holder is a Node2D.
	_holder = Node2D.new()
	add_child(_holder)
	for scene in BURST_SCENES:
		var key: String = scene.resource_path
		var list: Array = []
		for i in PREWARM_PER_SCENE:
			var burst = scene.instantiate()
			burst.set("_pooled", true)
			burst.set_meta(&"pool_key", key)
			_holder.add_child(burst)
			list.append(burst)
		_available[key] = list

## Takes a burst from the pool (or makes one) and plays it at "at" under "parent". The add
## is deferred, like the old call_deferred("add_child"): these bursts spawn from area/body
## collision callbacks. The fire is deferred once more so the GPU buffer gets a frame to
## settle, matching each script's original one-frame wait.
func acquire(scene: PackedScene, parent: Node, at: Vector2) -> Node:
	var key: String = scene.resource_path
	var burst = _take(key, scene)
	burst.set("_pooled", true)
	burst.set_meta(&"pool_key", key)
	var p: Node = parent if is_instance_valid(parent) else _holder
	call_deferred("_spawn", burst, p, at)
	return burst

## Returns a burst to the pool (called by the burst's own script when it finishes).
func recycle(burst) -> void:
	if not is_instance_valid(burst):
		return
	call_deferred("_park", burst)

## Reuses a parked burst or instantiates a new one past the warm-up.
func _take(key: String, scene: PackedScene) -> Node:
	var list: Array = _available.get(key, [])
	while not list.is_empty():
		var burst = list.pop_back()
		if is_instance_valid(burst):
			return burst
	return scene.instantiate()

func _spawn(burst: Node, parent: Node, at: Vector2) -> void:
	if not is_instance_valid(burst):
		return
	var p: Node = parent if is_instance_valid(parent) else _holder
	var old: Node = burst.get_parent()
	if old != null:
		old.remove_child(burst)
	p.add_child(burst)
	burst.call_deferred("pool_fire", at)

func _park(burst) -> void:
	if not is_instance_valid(burst):
		return
	if burst.get_parent() == _holder:
		return
	var key: String = burst.get_meta(&"pool_key") if burst.has_meta(&"pool_key") else ""
	burst.set_deferred("emitting", false)
	var parent: Node = burst.get_parent()
	if parent != null:
		parent.remove_child(burst)
	_holder.add_child(burst)
	if key != "" and _available.has(key):
		var list: Array = _available[key]
		if not list.has(burst):
			list.append(burst)
