extends Area3D

signal triggered(world_pos: Vector3)

@onready var visual_root: Node3D = $VisualRoot

var _triggered: bool = false


func _ready() -> void:
	_build_trap_geometry()
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _triggered:
		return
	if body.is_in_group("player"):
		if bool(body.get("is_hidden")) or bool(body.get("controls_locked")):
			return
		_triggered = true
		set_deferred("monitoring", false)
		triggered.emit(global_position)
		queue_free()


func _build_trap_geometry() -> void:
	# Invisible hidden trigger so players never spot camscreen traps on the floor ahead of time
	pass
