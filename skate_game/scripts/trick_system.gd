extends Resource
class_name TrickSystem

signal trick_resolved(trick_name: String, points: int, combo_multiplier: float)

@export_range(1, 8, 1) var max_tricks_per_combo: int = 6
@export_range(0.35, 3.0, 0.05) var combo_window: float = 1.35
@export_range(0.05, 0.5, 0.01) var multiplier_step: float = 0.22
@export_range(1.0, 4.0, 0.05) var max_multiplier: float = 2.75

func resolve_direction(sector: Vector2, combo_depth: int = 0) -> Dictionary:
	if sector == Vector2(-1.0, 0.0):
		var left_variants := [
			{"name":"KICKFLIP","points":420,"flip":1.0,"shove":0.0,"spin":0.0},
			{"name":"HARDFLIP","points":690,"flip":1.0,"shove":-0.5,"spin":0.0},
			{"name":"VARIAL KICKFLIP","points":640,"flip":1.0,"shove":0.5,"spin":0.0}
		]
		return left_variants[combo_depth % left_variants.size()].duplicate(true)
	if sector == Vector2(1.0, 0.0):
		var right_variants := [
			{"name":"HEELFLIP","points":460,"flip":-1.0,"shove":0.0,"spin":0.0},
			{"name":"INWARD 360 FLIP","points":910,"flip":-1.0,"shove":1.0,"spin":0.0},
			{"name":"VARIAL HEELFLIP","points":670,"flip":-1.0,"shove":0.5,"spin":0.0}
		]
		return right_variants[combo_depth % right_variants.size()].duplicate(true)
	if sector == Vector2(0.0, -1.0):
		var shove_variants := [
			{"name":"POP SHOVE-IT","points":360,"flip":0.0,"shove":0.5,"spin":0.0},
			{"name":"360 SHOVE-IT","points":610,"flip":0.0,"shove":1.0,"spin":0.0},
			{"name":"BIGSPIN","points":780,"flip":0.0,"shove":1.0,"spin":0.5}
		]
		return shove_variants[combo_depth % shove_variants.size()].duplicate(true)
	if sector == Vector2(-1.0, 1.0):
		return {"name":"VARIAL KICKFLIP","points":640,"flip":1.0,"shove":0.5,"spin":0.0}
	if sector == Vector2(-1.0, -1.0):
		return {"name":"360 FLIP","points":860,"flip":1.0,"shove":1.0,"spin":0.0}
	if sector == Vector2(1.0, 1.0):
		return {"name":"VARIAL HEELFLIP","points":670,"flip":-1.0,"shove":0.5,"spin":0.0}
	if sector == Vector2(1.0, -1.0):
		return {"name":"INWARD 360 FLIP","points":910,"flip":-1.0,"shove":1.0,"spin":0.0}
	return {}

func resolve_keyboard(flip_pressed: bool, shove_pressed: bool, spin_pressed: bool, combo_depth: int = 0) -> Dictionary:
	if flip_pressed and shove_pressed and spin_pressed:
		return {"name":"INWARD HARDFLIP","points":1120,"flip":-1.0,"shove":1.0,"spin":0.0}
	if flip_pressed and shove_pressed:
		return {"name":"HARDFLIP","points":690,"flip":1.0,"shove":-0.5,"spin":0.0}
	if flip_pressed and spin_pressed:
		return {"name":"VARIAL KICKFLIP","points":640,"flip":1.0,"shove":0.5,"spin":0.0}
	if shove_pressed and spin_pressed:
		return {"name":"BIGSPIN","points":780,"flip":0.0,"shove":1.0,"spin":0.5}
	if spin_pressed:
		return {"name":"BACKSIDE 180","points":520,"flip":0.0,"shove":0.0,"spin":0.5}
	if flip_pressed:
		return resolve_direction(Vector2.LEFT, combo_depth)
	if shove_pressed:
		return resolve_direction(Vector2(0.0, -1.0), combo_depth)
	return {}

func resolve_grind_style(flip_pressed: bool, shove_pressed: bool) -> String:
	if flip_pressed and shove_pressed:
		return "BLUNTSLIDE"
	if flip_pressed:
		return "CROOKED GRIND"
	if shove_pressed:
		return "NOSEGRIND"
	return "50-50 GRIND"

func resolve_grind_style_from_sector(sector: Vector2) -> String:
	if sector.x < -0.5 and absf(sector.y) > 0.5:
		return "BLUNTSLIDE"
	if sector.x > 0.5 and sector.y > 0.5:
		return "CROOKED GRIND"
	if sector.x > 0.5 and sector.y < -0.5:
		return "NOSEGRIND"
	if sector.x > 0.5 and absf(sector.y) <= 0.1:
		return "50-50 GRIND"
	return ""

func grind_points(style_name: String) -> int:
	match style_name:
		"NOSEGRIND":
			return 125
		"CROOKED GRIND":
			return 145
		"BLUNTSLIDE":
			return 185
		_:
			return 105

func combo_score_multiplier(chain_count: int) -> float:
	return minf(max_multiplier, 1.0 + maxf(0, chain_count - 1) * multiplier_step)
