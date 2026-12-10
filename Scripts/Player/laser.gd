extends Area2D

const MAX_LIFE: float = 4.0
@export var speed = 2100
@export var enemy_laser_particles: PackedScene

var direction = Vector2.ZERO
## Pool state: true while the laser is flying. Set by PlayerLaserPool.pool_activate and
## cleared by pool_sleep; also the idempotency guard for PlayerLaserPool.release (mirrors
## enemy_laser.gd's is_active).
var is_active: bool = false

## Real seconds flown. Past MAX_LIFE the laser is recycled even if it never hit anything,
## so a missed shot can't leak forever (the real cost on weak hardware).
var _life: float = 0.0

@onready var laser_light: PointLight2D = $PointLight2D

func _ready() -> void:
	# OPTIMIZATION: Disable PointLight2D shadows and force nearest filtering on mobile/web.
	# Hundreds of lasers casting dynamic shadows causes massive GPU fill-rate lag.
	if GameManager.mobile_mode_active or OS.has_feature("mobile") or OS.has_feature("web") or GameManager.force_web_mode:
		if is_instance_valid(laser_light):
			laser_light.shadow_enabled = false
			laser_light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

# Called when the node enters the scene tree for the first time.
func start(start_direction: Vector2):
	direction = start_direction
	rotation = direction.angle() + PI / 2

## Wakes the laser up from PlayerLaserPool: resets position, heading and life, then turns
## collision monitoring back on. The names differ from enemy_laser's activate/deactivate on
## purpose: consumers tell enemy and player lasers apart by has_method("deactivate").
func pool_activate(spawn_position: Vector2, fire_direction: Vector2) -> void:
	is_active = true
	_life = 0.0
	global_position = spawn_position
	start(fire_direction)
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	show()

## Puts the laser back to sleep for PlayerLaserPool: turns off collision and hides the
## sprite. The pool then takes it out of the tree, so an idle laser costs nothing.
func pool_sleep() -> void:
	is_active = false
	direction = Vector2.ZERO
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	hide()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var unscaled_delta = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	position += direction * speed * unscaled_delta
	_life += unscaled_delta
	if _life > MAX_LIFE:
		PlayerLaserPool.release(self)
		return

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("asteroides"):
		PlayerLaserPool.release(self)
	if area.is_in_group("enemy_laser"):
		
		if enemy_laser_particles:
			var hit_at: Vector2 = (global_position + area.global_position) / 2
			ParticlePool.acquire(enemy_laser_particles, get_parent(), hit_at)

		EnemyLaserPool.release(area)
		PlayerLaserPool.release(self)
