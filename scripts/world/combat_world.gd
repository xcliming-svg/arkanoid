extends RefCounted
## Ephemeral session-owned world. The existing Phase6Model retains HP, skill,
## cooldown, economy and UI status ownership. No persistence changes.
const Sim = preload("res://scripts/world/legion_simulation.gd")
const Player = preload("res://scripts/world/player_ball_world.gd")
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
const SEASONS := [&"spring",&"summer",&"autumn",&"winter"]
var sim := Sim.new()
var player := Player.new()
var stage := 0

func start(stage_id: int, seed: int, wall_sink: Callable) -> bool:
	if not sim.start(stage_id,seed,wall_sink):
		return false
	player.configure(sim)
	stage = stage_id
	return true

func clear() -> void:
	player.clear()
	sim.clear()
	stage = 0

func matches_field(id: StringName) -> bool:
	return stage > 0 and id == SEASONS[floori(float(stage-1)/4.0)]

func step(shield_width: float) -> bool:
	player.shield_half_width = maxf(0.0,shield_width)
	return sim.step([],[],player.tick,player.apply_frontstop)

func snapshot() -> Dictionary:
	return {"enemy":sim.snapshot(),"player":player.snapshot(),"stage":stage}

func seconds_left() -> int:
	return maxi(0,ceili(float(int(sim.profile.get("duration_ticks",0))-sim.now_tick)/60.0))
