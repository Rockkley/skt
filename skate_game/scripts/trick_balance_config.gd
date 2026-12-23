extends Resource
class_name TrickBalanceConfig

# Data-only balance settings. Runtime behavior belongs to TrickSystem.
@export_range(1, 8, 1) var max_tricks_per_combo: int = 6
@export_range(0.35, 3.0, 0.05) var combo_window: float = 1.35
@export_range(0.05, 0.5, 0.01) var multiplier_step: float = 0.22
@export_range(1.0, 4.0, 0.05) var max_multiplier: float = 2.75
