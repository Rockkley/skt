extends RefCounted
class_name RunnerGameStateMachine

enum State {
	TITLE,
	RUNNING,
	PAUSED,
	CRASH_SEQUENCE,
	GAME_OVER
}

signal state_changed(previous_state: State, next_state: State)

var current_state: State = State.TITLE

func get_state_name() -> String:
	match current_state:
		State.TITLE:
			return "TITLE"
		State.RUNNING:
			return "RUNNING"
		State.PAUSED:
			return "PAUSED"
		State.CRASH_SEQUENCE:
			return "CRASH_SEQUENCE"
		State.GAME_OVER:
			return "GAME_OVER"
	return "UNKNOWN"

func can_transition_to(next_state: State) -> bool:
	if current_state == next_state:
		return true

	match current_state:
		State.TITLE:
			return next_state == State.RUNNING
		State.RUNNING:
			return next_state == State.PAUSED or next_state == State.CRASH_SEQUENCE
		State.PAUSED:
			return next_state == State.RUNNING
		State.CRASH_SEQUENCE:
			return next_state == State.GAME_OVER
		State.GAME_OVER:
			return next_state == State.RUNNING or next_state == State.TITLE
	return false

func transition_to(next_state: State) -> bool:
	if not can_transition_to(next_state):
		return false
	if current_state == next_state:
		return true

	var previous_state := current_state
	current_state = next_state
	state_changed.emit(previous_state, current_state)
	return true
