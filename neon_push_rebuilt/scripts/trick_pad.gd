extends Control

signal trick_selected(action_name: String)

var active_pointer := -1
var pointer_position := Vector2.ZERO
var is_active := false

const ACTIONS := {
	"left": "kickflip",
	"right": "heelflip",
	"up": "shove_it",
	"down": "bigspin",
	"up_left": "360_flip",
	"up_right": "inward_360_flip",
	"down_left": "varial_kickflip",
	"down_right": "varial_heelflip"
}

func _ready() -> void:
	custom_minimum_size = Vector2(150.0, 150.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.46
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and active_pointer == -1 and touch.position.distance_to(global_position + center) <= radius + 12.0:
			active_pointer = touch.index
			is_active = true
			pointer_position = touch.position - global_position
			queue_redraw()
			accept_event()
		elif not touch.pressed and touch.index == active_pointer:
			_release_trick(touch.position - global_position)
			accept_event()
	elif event is InputEventScreenDrag and active_pointer == (event as InputEventScreenDrag).index:
		pointer_position = (event as InputEventScreenDrag).position - global_position
		queue_redraw()
		accept_event()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed and mouse.position.distance_to(center) <= radius + 12.0:
			active_pointer = -2
			is_active = true
			pointer_position = mouse.position
			queue_redraw()
			accept_event()
		elif mouse.button_index == MOUSE_BUTTON_LEFT and not mouse.pressed and active_pointer == -2:
			_release_trick(mouse.position)
			accept_event()
	elif event is InputEventMouseMotion and active_pointer == -2:
		pointer_position = (event as InputEventMouseMotion).position
		queue_redraw()
		accept_event()

func _release_trick(local_position: Vector2) -> void:
	var delta := local_position - size * 0.5
	if delta.length() > minf(size.x, size.y) * 0.18:
		var sector_x := -1 if delta.x < -delta.length() * 0.38 else (1 if delta.x > delta.length() * 0.38 else 0)
		var sector_y := -1 if delta.y < -delta.length() * 0.38 else (1 if delta.y > delta.length() * 0.38 else 0)
		var key := ""
		if sector_x == 0:
			key = "up" if sector_y < 0 else "down"
		elif sector_y == 0:
			key = "left" if sector_x < 0 else "right"
		else:
			key = ("up_" if sector_y < 0 else "down_") + ("left" if sector_x < 0 else "right")
		if ACTIONS.has(key):
			trick_selected.emit(str(ACTIONS[key]))
	active_pointer = -1
	is_active = false
	pointer_position = Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.44
	draw_circle(center, radius, Color(0.025, 0.045, 0.065, 0.88))
	draw_arc(center, radius, 0.0, TAU, 64, Color("#e5a84f"), 2.0, true)
	draw_arc(center, radius * 0.62, 0.0, TAU, 48, Color(0.65, 0.72, 0.75, 0.48), 1.0, true)
	for angle in range(8):
		var a := TAU * float(angle) / 8.0
		var inner := center + Vector2(cos(a), sin(a)) * radius * 0.67
		var outer := center + Vector2(cos(a), sin(a)) * radius * 0.88
		draw_line(inner, outer, Color(0.65, 0.72, 0.75, 0.55), 1.0, true)
	draw_circle(center, 16.0, Color("#e5a84f") if is_active else Color("#52616b"))
	draw_string(ThemeDB.fallback_font, center + Vector2(-24.0, -radius - 4.0), "TRICK", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f4e7d3"))
	if is_active:
		draw_line(center, pointer_position, Color("#ff587a"), 4.0, true)
		draw_circle(pointer_position, 8.0, Color("#ff587a"))
