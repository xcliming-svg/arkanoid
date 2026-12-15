extends SceneTree
## Choose an isolated zero-balance V1 checkpoint whose real ST01 simulation
## produces a heart early. Release code and drop probabilities stay unchanged.
const World = preload("res://scripts/world/combat_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for candidate in range(32):
		var session_id := "drop_browser_fixture_%d" % candidate
		var seed := hash(session_id)
		var model := Model.new()
		model.activate("battle")
		var world := World.new()
		var sink := func(amount: float) -> bool:
			var result := model.apply_castle_damage(amount)
			return bool(result.ok) and float(model.snapshot().hp) > 0.0
		if not world.start(1,seed,sink):
			printerr("DROP_PROBE_SESSION_FAIL world start")
			quit(1)
			return
		model.set_world_adapter(world.player.accept)
		var found := false
		var ticks := 0
		for i in range(1800):
			if world.advance_battle(model) != "running":
				break
			ticks = i+1
			if int(world.drops.stats.generated_heart_tokens) > 0 and int(world.drops.stats.paid_coins) > 0:
				found = true
				break
		model.set_world_adapter(Callable())
		world.clear()
		if found:
			print("DROP_PROBE_SESSION ",session_id," seed=",seed," first_heart_by_tick=",ticks)
			print("ARKANOID_DROP_PROBE_SESSION_OK")
			quit(0)
			return
	printerr("DROP_PROBE_SESSION_FAIL no candidate in bounded search")
	quit(1)
