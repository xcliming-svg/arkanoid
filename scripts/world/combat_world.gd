extends RefCounted
## Ephemeral session-owned world. Model retains HP and economy ownership.
const Sim = preload("res://scripts/world/legion_simulation.gd")
const SimV3 = preload("res://scripts/world/campaign_v3_simulation.gd")
const Player = preload("res://scripts/world/player_ball_world.gd")
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
const Drops = preload("res://scripts/world/drop_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const SEASONS := [&"spring",&"summer",&"autumn",&"winter"]
const FX = preload("res://scripts/world/combat_fx_state.gd")
var fx := FX.new()
var sim: Sim = Sim.new()
var player := Player.new()
var drops := Drops.new()
var stage := 0
var battle_seed := 0
var settlement_ticks := 0
var fault := ""
var _paying := false

func start(stage_id: int, seed: int, wall_sink: Callable) -> bool:
	clear()
	if sim is SimV3:
		sim = Sim.new()
	if not sim.start(stage_id,seed,wall_sink):
		return false
	player.configure(sim)
	stage = stage_id
	battle_seed = seed
	return true

## Explicit verified-data entry for V3. Production activation remains
## gated until official content and acceptance checks are complete.
func start_v3(stage_id: int, seed: int, wall_sink: Callable, database: RefCounted, stage_combat: Dictionary = {}, compact_mode: bool = false) -> bool:
	clear()
	var next := SimV3.new()
	if not next.set_database(database) or not next.start_campaign(stage_id, seed, wall_sink, stage_combat, compact_mode):
		return false
	sim = next
	drops.dense = bool(sim.profile.get("early_density",false))
	player.configure(sim)
	stage = stage_id
	battle_seed = seed
	return true

func enable_fx() -> void:
	fx.enabled = true
	fx.dense = bool(sim.profile.get("early_density",false))
	fx.enhanced_debris = bool(sim.profile.get("enhanced_debris",false))
	fx.field = Rect2(0,0,float(sim.profile.field_width),float(sim.profile.wall_top))
	sim.fx_sink = fx.event

func clear() -> void:
	fx.reset()
	fx.enabled = false
	sim.fx_sink = Callable()
	player.clear()
	sim.clear()
	drops.reset()
	stage = 0
	settlement_ticks = 0
	fault = ""
	_paying = false

func commands_locked() -> bool:
	return _paying or sim.ended or not fault.is_empty()

func matches_field(id: StringName) -> bool:
	return stage > 0 and id == SEASONS[floori(float(stage-1)/4.0)]

# Empty rules are reserved for standalone physics fixtures.
func step(shield_width: float, rules: Dictionary = {}) -> bool:
	player.shield_half_width = maxf(0.0,shield_width)
	fx.step()
	var previous := sim.boss_id
	var ok := sim.step([],[],player.tick,player.apply_frontstop)
	fx.capture(player.balls,sim._projectiles)
	if previous==0 and sim.boss_id!=0:
		player.clear_target_marks()
		fx.enhanced_debris = false
	if rules.is_empty():
		return ok
	var deaths := sim.drain_deaths()
	if not ok or not drops.advance():
		fault = sim.fault if not ok else "unapproved drop batch"
		return false
	for death in deaths:
		if not drops.spawn(death,rules,battle_seed,float(sim.profile.field_width),float(sim.profile.wall_top),sim.profile.coin_scale):
			fault = "duplicate death"
			return false
	return true

# Shared production/runner tick. Returns running, settled, defeat or error.
func advance_battle(model: Model) -> String:
	if _paying or not fault.is_empty():
		return "error"
	if not model.can_advance_battle():
		return "running"
	if float(model.snapshot().hp)<=0:
		drops.discard()
		return "defeat"
	if sim.ended:
		if sim.outcome != "boss_defeated" or float(model.snapshot().hp) <= 0.0:
			drops.discard()
			return "defeat"
		if not drops.pending():
			return "settled"
		fx.step()
		settlement_ticks += 1
		if not drops.advance():
			fault = "unapproved settlement batch"
	else:
		model.tick(1.0/60.0)
		if not step(model.shield_reflection_half_width(float(sim.profile.field_width)),model.economy_rules()):
			fault = "combat/drop step failed: "+fault
	if sim._basic_delay>0:
		model.delay_main(sim._basic_delay)
		sim._basic_delay = 0
	if not fault.is_empty():
		drops.discard()
		return "error"
	if float(model.snapshot().hp) <= 0.0 or sim.outcome == "defeat":
		drops.discard()
		return "defeat"
	var arrived := drops.arrival()
	if not arrived.is_empty():
		_paying = true
		var result: Dictionary = model.apply_drop_rewards(int(arrived.coins),float(arrived.heal))
		var approved := bool(result.ok) and drops.approve(int(arrived.id),float(result.get("actual_heal",0.0)))
		_paying = false
		if not approved:
			fault = "drop reward rejected"
			drops.discard()
			return "error"
	if sim.ended:
		if not drops.pending():
			return "settled"
		if settlement_ticks >= 90:
			fault = "settlement exceeded 90 ticks"
			drops.discard()
			return "error"
		model.set_settling(true)
	return "running"

func snapshot() -> Dictionary:
	return {"enemy":sim.snapshot(),"player":player.snapshot(),"stage":stage,"drops":drops.visible_tokens(),"effects":drops.effects.duplicate(true)}

func seconds_left() -> int:
	return sim.display_seconds()
