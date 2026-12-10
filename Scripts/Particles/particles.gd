extends CPUParticles2D

## True when this burst came from ParticlePool (see enemy_ship_exp_particles.gd).
var _pooled: bool = false

func _ready() -> void:
	if GameManager.mobile_mode_active or OS.has_feature("web") or GameManager.force_web_mode:
		lifetime = 0.4
		amount = 8
	fixed_fps = 0
	fract_delta = true
	if not _pooled:
		emitting = true

## ParticlePool re-arm: replay this burst at a new spot (first use and every reuse).
func pool_fire(at: Vector2) -> void:
	global_position = at
	restart()
	emitting = true

func _on_finished() -> void:
	if _pooled:
		ParticlePool.recycle(self)
	else:
		queue_free()
