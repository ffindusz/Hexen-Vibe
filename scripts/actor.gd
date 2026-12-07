class_name Actor
extends CharacterBody3D
## Shared movement for the player and monsters: gravity and climbing small steps.

const STEP_H := 0.45
const GRAVITY := 22.0

var health := 100.0


func step_move() -> void:
	var delta := get_physics_process_delta_time()
	var hv := Vector3(velocity.x, 0.0, velocity.z) * delta
	if is_on_floor() and hv.length() > 0.0005:
		var xf := global_transform
		if test_move(xf, hv):
			var up := Vector3(0, STEP_H, 0)
			if not test_move(xf, up) and not test_move(xf.translated(up), hv):
				global_position += up
	move_and_slide()
