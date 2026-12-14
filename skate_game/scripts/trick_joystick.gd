extends Control

signal axis_changed(value: Vector2)
signal flicked(direction: Vector2)

const DEAD_ZONE := 0.16
const FLICK_THRESHOLD := 0.58
const SECTOR_THRESHOLD := 0.34
const GESTURE_REARM_THRESHOLD := 0.22
const STICK_RADIUS_RATIO := 0.31

var axis_value := Vector2.ZERO
var active_sector := Vector2.ZERO
var gesture_armed := true
var active_touch := -1
var mouse_active := false
var ground_context := true
var moving_context := false
var preview_text := ""

func _ready() -> void:
	name = "TrickJoystick"
	custom_minimum_size = Vector2(280.0, 280.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	queue_redraw()

func set_context(is_grounded: bool, is_moving: bool) -> void:
	var context_changed := ground_context != is_grounded
	if context_changed:
		preview_text = ""
	ground_context = is_grounded
	moving_context = is_moving
	queue_redraw()
	# Re-evaluate the current gesture when landing or taking off. Otherwise
	# the preview disappears until the player moves their finger again.
	if context_changed:
		axis_changed.emit(axis_value)

func set_preview(value: String) -> void:
	preview_text = value
	queue_redraw()

func _stick_radius() -> float:
	return minf(size.x, size.y) * STICK_RADIUS_RATIO

func _get_layout_metrics() -> Dictionary:
	var center := size * 0.5
	var radius := _stick_radius()
	var preview_width := maxf(1.0, size.x - 12.0)
	var bottom_label_y := minf(size.y - 21.0, center.y + radius + 26.0)
	return {
		"radius": radius,
		"top_label_y": maxf(12.0, center.y - radius - 22.0),
		"bottom_label_y": bottom_label_y,
		"preview_x": (size.x - preview_width) * 0.5,
		"preview_width": preview_width,
		"preview_y": minf(size.y - 6.0, bottom_label_y + 15.0)
	}

func _draw_centered_label(font: Font, value: String, baseline_y: float, max_width: float, font_size: int, color: Color) -> void:
	var label_width := minf(max_width, maxf(1.0, size.x - 12.0))
	var label_x := (size.x - label_width) * 0.5
	draw_string(font, Vector2(label_x, baseline_y), value, HORIZONTAL_ALIGNMENT_CENTER, label_width, font_size, color)

func _gui_input(event: InputEvent) -> void:
	# Control._gui_input delivers pointer positions in this Control's local
	# coordinate space. Converting them through the global canvas transform a
	# second time subtracts the HUD offset and pins the virtual stick to a corner.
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
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			mouse_active = mouse_button.pressed
			if mouse_active:
				_update_from_pointer(mouse_button.position)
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
		# Radial dead-zone with a gentle response curve: quiet touches stay
		# neutral, but the final half of the throw still reaches full steering.
		var remapped := (raw_magnitude - DEAD_ZONE) / (1.0 - DEAD_ZONE)
		magnitude = pow(clampf(remapped, 0.0, 1.0), 1.12)
	var direction := Vector2(offset.x, -offset.y).normalized() if distance > 0.001 else Vector2.ZERO
	_set_axis(direction * magnitude)

func _set_axis(next_value: Vector2) -> void:
	axis_value = next_value.limit_length(1.0)
	axis_changed.emit(axis_value)
	if axis_value.length() >= FLICK_THRESHOLD and gesture_armed:
		var sector := quantize_direction(axis_value)
		if sector != Vector2.ZERO:
			active_sector = sector
			gesture_armed = false
			flicked.emit(sector)
	elif axis_value.length() <= GESTURE_REARM_THRESHOLD:
		active_sector = Vector2.ZERO
		gesture_armed = true
	queue_redraw()

func _release_stick() -> void:
	axis_value = Vector2.ZERO
	active_sector = Vector2.ZERO
	gesture_armed = true
	axis_changed.emit(Vector2.ZERO)
	queue_redraw()

func _exit_tree() -> void:
	# Never leave steering held if the HUD is removed while a finger is down.
	if not axis_value.is_zero_approx():
		axis_changed.emit(Vector2.ZERO)
	axis_value = Vector2.ZERO
	active_sector = Vector2.ZERO
	active_touch = -1
	mouse_active = false

static func quantize_direction(value: Vector2) -> Vector2:
	if value.length() < FLICK_THRESHOLD:
		return Vector2.ZERO
	var direction := value.normalized()
	var horizontal := absf(direction.x)
	var vertical := absf(direction.y)
	if horizontal >= SECTOR_THRESHOLD and vertical >= SECTOR_THRESHOLD:
		return Vector2(signf(direction.x), signf(direction.y))
	if horizontal >= vertical:
		return Vector2(signf(direction.x), 0.0)
	return Vector2(0.0, signf(direction.y))

func _draw() -> void:
	var center := size * 0.5
	var layout := _get_layout_metrics()
	var radius := float(layout["radius"])
	var knob := center + Vector2(axis_value.x, -axis_value.y) * radius

	draw_circle(center + Vector2(0.0, 5.0), radius + 19.0, Color(0.0, 0.0, 0.0, 0.24))
	draw_circle(center, radius + 15.0, Color(0.025, 0.045, 0.055, 0.78))
	draw_arc(center, radius + 14.0, 0.0, TAU, 72, Color(0.72, 0.79, 0.77, 0.58), 2.0, true)
	draw_arc(center, radius, 0.0, TAU, 72, Color(0.82, 0.86, 0.82, 0.17), 1.0, true)
	draw_line(center + Vector2(-radius * 0.72, 0.0), center + Vector2(radius * 0.72, 0.0), Color(0.78, 0.82, 0.78, 0.14), 1.0)
	draw_line(center + Vector2(0.0, -radius * 0.72), center + Vector2(0.0, radius * 0.72), Color(0.78, 0.82, 0.78, 0.14), 1.0)

	var font := ThemeDB.fallback_font
	var label_color := Color(0.90, 0.88, 0.81, 0.74)
	if ground_context:
		_draw_centered_label(font, "NOLLIE", float(layout["top_label_y"]), 84.0, 10, label_color)
		_draw_centered_label(font, "OLLIE", float(layout["bottom_label_y"]), 84.0, 11, Color("e8b16d"))
		draw_string(font, center + Vector2(-radius - 30.0, 4.0), "MANUAL", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 10, label_color)
		draw_string(font, center + Vector2(radius - 18.0, 4.0), "GRIND", HORIZONTAL_ALIGNMENT_CENTER, 55.0, 10, label_color)
	else:
		_draw_centered_label(font, "VARIAL", float(layout["top_label_y"]), 84.0, 10, label_color)
		_draw_centered_label(font, "SHOVE", float(layout["bottom_label_y"]), 84.0, 10, label_color)
		draw_string(font, center + Vector2(-radius - 21.0, 4.0), "KICK", HORIZONTAL_ALIGNMENT_CENTER, 46.0, 10, label_color)
		draw_string(font, center + Vector2(radius - 13.0, 4.0), "HEEL", HORIZONTAL_ALIGNMENT_CENTER, 46.0, 10, label_color)

	if not preview_text.is_empty():
		var preview_color := Color("f2d7ad") if ground_context else Color("e8b16d")
		draw_string(font, Vector2(float(layout["preview_x"]), float(layout["preview_y"])), preview_text, HORIZONTAL_ALIGNMENT_CENTER, float(layout["preview_width"]), 12, preview_color)
	elif ground_context and not moving_context:
		draw_string(font, Vector2(float(layout["preview_x"]), float(layout["preview_y"])), "OLLIE READY · STANDING STILL", HORIZONTAL_ALIGNMENT_CENTER, float(layout["preview_width"]), 9, Color("82cdbb"))

	var knob_color := Color("e8b16d") if axis_value.length() > DEAD_ZONE else Color("d6ddd6")
	var knob_radius := minf(size.x, size.y) * 0.125
	draw_circle(knob + Vector2(0.0, 4.0), knob_radius + 2.0, Color(0.0, 0.0, 0.0, 0.24))
	draw_circle(knob, knob_radius, Color(0.045, 0.075, 0.085, 0.97))
	draw_arc(knob, knob_radius, 0.0, TAU, 48, knob_color, 2.5, true)
	draw_circle(knob, 6.0, knob_color)
