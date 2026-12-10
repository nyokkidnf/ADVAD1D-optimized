extends Node
## Autoload: PlayerLaserPool
## Global object pool for the player's and the ally saws' lasers (Scenes/laser.tscn).
## Mirrors EnemyLaserPool: it pre-instantiates a set of lasers at startup and recycles
## them instead of calling instantiate() / queue_free() on every shot. On top of cutting
## the allocation churn, it fixes a real leak: a player laser that misses everything used
## to fly forever, and each one kept an Area2D, a PointLight2D and its trail running.
## laser.gd recycles itself when it hits something or after MAX_LIFE seconds.

const LASER_SCENE: PackedScene = preload("res://Scenes/laser.tscn")
const PREWARM_COUNT: int = 40

var _available: Array = []

func _ready() -> void:
	for i in PREWARM_COUNT:
		var laser = LASER_SCENE.instantiate()
		# Kept out of the tree (no parent): an idle laser does not process, render or collide.
		laser.pool_sleep()
		_available.append(laser)

## Takes a laser out of the pool, parents it and wakes it up at the muzzle. The parent is
## the shooter's parent (the arena), so a laser outlives the ship that fired it.
func acquire(parent: Node, spawn_position: Vector2, fire_direction: Vector2) -> Node:
	var laser = _take_available()
	parent.add_child(laser)
	laser.pool_activate(spawn_position, fire_direction)
	return laser

## Returns a laser to the pool. Idempotent (is_active guards a double release, e.g. the
## target disposing it in the same frame the laser recycles itself).
func release(laser) -> void:
	if not is_instance_valid(laser) or not laser.is_active:
		return
	laser.pool_sleep()
	# Defer the reparent: don't touch the tree during an area_entered signal.
	call_deferred("_recycle", laser)

## Fetches a laser, skipping dead references (e.g. ones freed by a scene reload); the pool
## grows on demand past the warm-up, like EnemyLaserPool.
func _take_available() -> Node:
	while not _available.is_empty():
		var laser = _available.pop_back()
		if is_instance_valid(laser):
			return laser
	return LASER_SCENE.instantiate()

## Removes the laser from the scene tree and pushes it back into the available pool.
func _recycle(laser) -> void:
	if not is_instance_valid(laser):
		return
	var parent = laser.get_parent()
	if parent != null:
		parent.remove_child(laser)
	if not _available.has(laser):
		_available.append(laser)
