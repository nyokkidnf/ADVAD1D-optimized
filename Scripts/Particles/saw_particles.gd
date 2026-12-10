extends GPUParticles2D

## True when this burst came from ParticlePool (see enemy_ship_exp_particles.gd).
var _pooled: bool = false

func _ready() -> void:
	emitting = false
	if GameManager.mobile_mode_active:
		lifetime = 0.4
	if _pooled:
		return
	# Waiting one frame allows Godot to reallocate memory (lifetime/amount)
	# without drawing the initial garbage data that causes giant particles.
	await get_tree().process_frame
	restart()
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
