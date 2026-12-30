class_name OneShotFx
extends Sprite2D
## Spielt einen Bildstreifen einmal ab und verschwindet (Explosion, Funkeln …).

var duration := 0.5

var _time := 0.0


static func spawn(parent: Node, at: Vector2, strip: Texture2D, frames: int, seconds: float) -> OneShotFx:
	var fx := OneShotFx.new()
	fx.texture = strip
	fx.hframes = frames
	fx.duration = seconds
	fx.position = at
	fx.z_index = 15
	parent.add_child(fx)
	return fx


func _process(delta: float) -> void:
	_time += delta
	if _time >= duration:
		queue_free()
		return
	frame = mini(int(_time / duration * hframes), hframes - 1)
