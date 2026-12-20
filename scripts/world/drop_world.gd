extends RefCounted
const Rules = preload("res://scripts/world/drop_rules.gd")
var dense := false
var coin_remainder := 0
var tick := 0
var tokens: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var batch: Dictionary = {}
var stats: Dictionary = {}
var _next_id := 1
var _next_batch := 1
var _seen: Dictionary = {}

func reset() -> void:
	dense = false
	coin_remainder = 0
	tick = 0
	tokens.clear()
	effects.clear()
	batch.clear()
	_seen.clear()
	_next_id = 1
	_next_batch = 1
	stats = {"generated_coins":0,"generated_heal":0,"generated_coin_tokens":0,"generated_heart_tokens":0,"paid_coins":0,"effective_heal":0.0,"excess_heal":0.0,"discarded_coins":0,"discarded_heal":0,"discarded_coin_tokens":0,"discarded_heart_tokens":0,"peak_tokens":0,"paid_coin_tokens":0,"paid_heart_tokens":0,"boss_coins":0}

@warning_ignore("integer_division")
func spawn(death: Dictionary, rules: Dictionary, seed: int, width: float, wall: float, scale: int = 10000) -> bool:
	if not death.get("eligible",true) or death.variant in ["G","A"]:
		return true
	if not death.get("coin") is int or death.coin<0 or scale<0:
		return false
	var death_id := int(death.instance_id)
	if _seen.has(death_id):
		return false
	_seen[death_id] = true
	var event := death.duplicate()
	if event.variant != "B":
		var scaled := coin_remainder+int(event.coin)*scale
		event.coin = scaled/10000
		coin_remainder = scaled%10000
	var reward := Rules.roll(event,rules,seed)
	var rng := Rules.stream(death,seed,"visual")
	var boss: bool = death.variant == "B"
	var count: int = reward.coins.size()+int(reward.hearts)
	for i in range(count):
		var coin: bool = i < reward.coins.size()
		var amount: int = reward.coins[i] if coin else 2
		var origin: Vector2 = death.center
		var spread := 32.0 if boss else (28.0 if dense else 12.0)
		var target := Vector2(clampf(origin.x+rng.randf_range(-spread,spread),4.5,width-4.5),wall-(4.5 if coin else 4.0))
		var duration := ceili(60.0*clampf(0.35+maxf(0.0,target.y-origin.y)/900.0,0.45,1.25))
		var delay: int = [0,7,15][i % 3] if boss else 0
		tokens.append({"id":_next_id,"death_id":death_id,"kind":"coin" if coin else "heart","amount":amount,"spawn_tick":tick,"delay_ticks":delay,"duration_ticks":duration,"start_pos":origin,"target_pos":target,"position":origin,"boss":boss})
		_next_id += 1
		if coin:
			stats.generated_coins += amount
			stats.generated_coin_tokens += 1
		else:
			stats.generated_heal += amount
			stats.generated_heart_tokens += 1
	stats.peak_tokens = maxi(int(stats.peak_tokens),tokens.size())
	return true

func advance() -> bool:
	if not batch.is_empty():
		return false
	tick += 1
	var remaining: Array[Dictionary] = []
	var arrived: Array[Dictionary] = []
	for token in tokens:
		var elapsed := tick-int(token.spawn_tick)-int(token.delay_ticks)
		if elapsed >= int(token.duration_ticks):
			token.position = token.target_pos
			arrived.append(token)
			continue
		if elapsed > 0:
			var t := float(elapsed)/float(token.duration_ticks)
			var origin: Vector2 = token.start_pos
			var target: Vector2 = token.target_pos
			var lift := (18.0 if dense else 8.0)*sin(PI*clampf(float(elapsed)/12.0,0.0,1.0))
			token.position = Vector2(lerpf(origin.x,target.x,t),maxf(0.0,lerpf(origin.y,target.y,t*t)-lift))
		remaining.append(token)
	tokens = remaining
	var visible: Array[Dictionary] = []
	for effect in effects:
		if int(effect.until) > tick:
			visible.append(effect)
	effects = visible
	if not arrived.is_empty():
		var coins := 0
		var heal := 0
		for token in arrived:
			if token.kind == "coin":
				coins += int(token.amount)
			else:
				heal += int(token.amount)
		batch = {"id":_next_batch,"coins":coins,"heal":heal,"tokens":arrived}
		_next_batch += 1
	return true

# Delayed groups still count towards settlement, even before they appear.
func visible_tokens() -> Array[Dictionary]:
	var visible: Array[Dictionary] = []
	for token in tokens:
		if tick >= int(token.spawn_tick) + int(token.delay_ticks):
			visible.append(token.duplicate())
	return visible

func pending() -> bool:
	return not tokens.is_empty() or not batch.is_empty()

func arrival() -> Dictionary:
	return batch.duplicate(true)

func approve(id: int, actual_heal: float) -> bool:
	if batch.is_empty() or int(batch.id) != id or not is_finite(actual_heal) or actual_heal < 0.0 or actual_heal > float(batch.heal):
		return false
	stats.paid_coins += int(batch.coins)
	stats.effective_heal += actual_heal
	stats.excess_heal += float(batch.heal)-actual_heal
	var heal_position := Vector2.ZERO
	for token in batch.tokens:
		if token.kind == "coin":
			stats.paid_coin_tokens += 1
			if token.boss:
				stats.boss_coins += int(token.amount)
		else:
			heal_position = token.target_pos
			stats.paid_heart_tokens += 1
		effects.append({"position":token.target_pos,"kind":token.kind,"until":tick+12})
	if actual_heal > 0.0:
		# Merge nearby-in-time heal feedback only. Payment is already complete.
		var merged := false
		for effect in effects:
			if effect.kind == "heal_text" and tick - int(effect.start_tick) < 6:
				effect.amount = float(effect.amount) + actual_heal
				effect.until = tick + 30
				merged = true
				break
		if not merged:
			effects.append({"position":heal_position,"kind":"heal_text","amount":actual_heal,"start_tick":tick,"until":tick+30})
	batch.clear()
	return true

func discard() -> void:
	var lost := tokens.duplicate()
	if not batch.is_empty():
		lost.append_array(batch.tokens)
	for token in lost:
		if token.kind == "coin":
			stats.discarded_coins += int(token.amount)
			stats.discarded_coin_tokens += 1
		else:
			stats.discarded_heal += int(token.amount)
			stats.discarded_heart_tokens += 1
	tokens.clear()
	batch.clear()
	effects.clear()

func accounting() -> Dictionary:
	var result := stats.duplicate()
	result["pending_coins"] = 0
	result["pending_heal"] = 0
	result["pending_coin_tokens"] = 0
	result["pending_heart_tokens"] = 0
	for token in tokens:
		result["pending_coins" if token.kind == "coin" else "pending_heal"] += int(token.amount)
		result["pending_coin_tokens" if token.kind == "coin" else "pending_heart_tokens"] += 1
	result["unapproved_coins"] = int(batch.get("coins",0))
	result["unapproved_heal"] = int(batch.get("heal",0))
	return result
