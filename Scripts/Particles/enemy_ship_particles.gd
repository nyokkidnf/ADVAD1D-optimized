extends CPUParticles2D

## True when this spark came from ParticlePool (see enemy_ship_exp_particles.gd).
var _pooled: bool = false

func _ready() -> void:
	# Enemy laser sparks: the arena's enemy colour (the player's laser, the enemy laser and
	# the arenas all spawn this scene, so it dresses itself).
	_apply_look()
	if not _pooled:
		emitting = true

## Recolors this spark for the current arena. ArenaEnemySkin caches its swaps, so
## re-applying on each pool reuse is cheap and keeps a reused spark in the arena it flies in.
func _apply_look() -> void:
	ArenaEnemySkin.apply(self)
	if GameManager.mobile_mode_active or OS.has_feature("web") or GameManager.force_web_mode:
		lifetime = 0.3
	else:
		lifetime = 0.7
		amount = 7
	fixed_fps = 0
	fract_delta = true

## ParticlePool re-arm: recolor for this arena, then replay at a new spot.
func pool_fire(at: Vector2) -> void:
	_apply_look()
	global_position = at
	restart()
	emitting = true

func _on_finished() -> void:
	if _pooled:
		ParticlePool.recycle(self)
	else:
		queue_free()
