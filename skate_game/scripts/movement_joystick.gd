extends Control

signal axis_changed(value: Vector2)

const DEAD_ZONE := 0.10
const STICK_RADIUS_RATIO := 0.31

var axis_value := Vector2.ZERO
var active_touch := -1
var mouse_active := false
var preview_text := ""

func _ready() -> void:
	name = "MovementJoystick"
	custom_minimum_size = Vector2(280.0, 280.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	queue_redraw()

func set_preview(value: String) -> void:
	preview_text = value
	queue_redraw()

func _stick_radius() -> float:
	return minf(size.x, size.y) * STICK_RADIUS_RATIO

func _gui_input(event: InputEvent) -> void:
	# Control-local coordinates are already transformed by Godot. Applying the
	# canvas transform a second time offsets the touch from the visible control.
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and active_touch == -1:
			active_touch = touch.index
			_update_from_pointer(touch.position)
			accept_event()
		elif not touch.pressed and touch.index == active_touch:
			_release_stick()
			active_touch = -1
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == active_touch:
			_update_from_pointer(drag.position)
			accept_event()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			mouse_active = button.pressed
			if mouse_active:
				_update_from_pointer(button.position)
			else:
				_release_stick()
			accept_event()
	elif event is InputEventMouseMotion and mouse_active:
		_update_from_pointer((event as InputEventMouseMotion).position)
		accept_event()

func _update_from_pointer(pointer: Vector2) -> void:
	var center := size * 0.5
	var radius := _stick_radius()
	if radius <= 1.0:
		_set_axis(Vector2.ZERO)
		return
	var offset := pointer - center
	var distance := offset.length()
	if distance > radius:
		offset = offset / distance * radius
		distance = radius
	var raw_magnitude := distance / radius
	var magnitude := 0.0
	if raw_magnitude > DEAD_ZONE:
		var remapped := (raw_magnitude - DEAD_ZONE) / (1.0 - DEAD_ZONE)
		magnitude = pow(clampf(remapped, 0.0, 1.0), 1.15)
	var direction := Vector2(offset.x, -offset.y).normalized() if distance > 0.001 else Vector2.ZERO
	_set_axis(direction * magnitude)

func _set_axis(next_value: Vector2) -> void:
	axis_value = next_value.limit_length(1.0)
	axis_changed.emit(axis_value)
	if axis_value.length() < 0.035:
		preview_text = ""
	elif absf(axis_value.y) > absf(axis_value.x) * 0.8:
		preview_text = "ACCELERATE" if axis_value.y > 0.0 else "BRAKE"
	else:
		preview_text = "CARVE RIGHT" if axis_value.x > 0.0 else "CARVE LEFT"
	queue_redraw()

func _release_stick() -> void:
	axis_value = Vector2.ZERO
	preview_text = ""
	axis_changed.emit(Vector2.ZERO)
	queue_redraw()

func _exit_tree() -> void:
	if not axis_value.is_zero_approx():
		axis_changed.emit(Vector2.ZERO)
	axis_value = Vector2.ZERO
	active_touch = -1
	mouse_active = false

func _draw() -> void:
	var center := size * 0.5
	var radius := _stick_radius()
	var knob := center + Vector2(axis_value.x, -axis_value.y) * radius
	var font := ThemeDB.fallback_font
	var base_label := Color(0.90, 0.88, 0.81, 0.76)

	draw_circle(center + Vector2(0.0, 5.0), radius + 18.0, Color(0.0, 0.0, 0.0, 0.24))
	draw_circle(center, radius + 14.0, Color(0.025, 0.045, 0.055, 0.82))
	draw_arc(center, radius + 13.0, 0.0, TAU, 72, Color(0.72, 0.79, 0.77, 0.62), 2.2, true)
	draw_arc(center, radius, 0.0, TAU, 72, Color(0.82, 0.86, 0.82, 0.18), 1.0, true)
	draw_line(center + Vector2(-radius * 0.72, 0.0), center + Vector2(radius * 0.72, 0.0), Color(0.78, 0.82, 0.78, 0.15), 1.0)
	draw_line(center + Vector2(0.0, -radius * 0.72), center + Vector2(0.0, radius * 0.72), Color(0.78, 0.82, 0.78, 0.15), 1.0)
	draw_string(font, center + Vector2(-38.0, -radius - 17.0), "ACCEL", HORIZONTAL_ALIGNMENT_CENTER, 76.0, 11, Color("82cdbb"))
	draw_string(font, center + Vector2(-38.0, radius + 29.0), "BRAKE", HORIZONTAL_ALIGNMENT_CENTER, 76.0, 11, Color("df9a79"))
	draw_string(font, center + Vector2(-radius - 32.0, 4.0), "LEFT", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 10, base_label)
	draw_string(font, center + Vector2(radius - 20.0, 4.0), "RIGHT", HORIZONTAL_ALIGNMENT_CENTER, 65.0, 10, base_label)
	if not preview_text.is_empty():
		draw_string(font, Vector2(8.0, size.y - 6.0), preview_text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, 12, Color("f2d7ad"))

	var knob_color := Color("82cdbb") if axis_value.length() > DEAD_ZONE else Color("d6ddd6")
	var knob_radius := minf(size.x, size.y) * 0.125
	draw_circle(knob + Vector2(0.0, 4.0), knob_radius + 2.0, Color(0.0, 0.0, 0.0, 0.25))
	draw_circle(knob, knob_radius, Color(0.045, 0.075, 0.085, 0.97))
	draw_arc(knob, knob_radius, 0.0, TAU, 48, knob_color, 2.5, true)
	draw_circle(knob, 6.0, knob_color)
