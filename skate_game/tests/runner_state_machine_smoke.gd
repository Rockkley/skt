extends SceneTree

const StateMachineScript = preload("res://scripts/runner_game_state_machine.gd")

func _initialize() -> void:
	var machine := StateMachineScript.new() as RunnerGameStateMachine
	if machine == null:
		push_error("RUNNER_STATE_SMOKE: state machine could not be created")
		quit(1)
		return

	if machine.current_state != RunnerGameStateMachine.State.TITLE:
		push_error("RUNNER_STATE_SMOKE: initial state must be TITLE")
		quit(1)
		return
	if machine.get_state_name() != "TITLE":
		push_error("RUNNER_STATE_SMOKE: compatibility state name did not report TITLE")
		quit(1)
		return

	if machine.transition_to(RunnerGameStateMachine.State.PAUSED):
		push_error("RUNNER_STATE_SMOKE: invalid TITLE -> PAUSED transition was accepted")
		quit(1)
		return

	var observed_transitions: Array[Vector2i] = []
	machine.state_changed.connect(func(previous: RunnerGameStateMachine.State, next: RunnerGameStateMachine.State) -> void:
		observed_transitions.append(Vector2i(previous, next))
	)

	var valid_path: Array[RunnerGameStateMachine.State] = [
		RunnerGameStateMachine.State.RUNNING,
		RunnerGameStateMachine.State.PAUSED,
		RunnerGameStateMachine.State.RUNNING,
		RunnerGameStateMachine.State.CRASH_SEQUENCE,
		RunnerGameStateMachine.State.GAME_OVER,
		RunnerGameStateMachine.State.RUNNING
	]
	for next_state in valid_path:
		if not machine.transition_to(next_state):
			push_error("RUNNER_STATE_SMOKE: valid transition path was rejected")
			quit(1)
			return

	if machine.current_state != RunnerGameStateMachine.State.RUNNING:
		push_error("RUNNER_STATE_SMOKE: final state mismatch")
		quit(1)
		return
	if machine.get_state_name() != "RUNNING":
		push_error("RUNNER_STATE_SMOKE: compatibility state name did not report RUNNING")
		quit(1)
		return
	if observed_transitions.size() != valid_path.size():
		push_error("RUNNER_STATE_SMOKE: state_changed signal count mismatch")
		quit(1)
		return

	print("RUNNER_STATE_SMOKE_OK")
	quit(0)
