extends RefCounted
## V1: independent per-death streams; never consume the simulation RNG.
static func stream(death: Dictionary, seed: int, salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%d:%d:%s" % [seed, int(death.stage), int(death.instance_id), salt]).sha256_text().substr(0,15).hex_to_int()
	return rng

static func roll(death: Dictionary, rules: Dictionary, seed: int) -> Dictionary:
	return calculate(death, rules, stream(death,seed,"heart").randf(), stream(death,seed,"fountain").randf(), stream(death,seed,"rounding").randi_range(0,9))

@warning_ignore("integer_division")
static func calculate(death: Dictionary, rules: Dictionary, heart_roll: float, fountain_roll: float, rounding_roll: int) -> Dictionary:
	var value := int(death.hp_hits)
	var count := 1
	var chance := 0.05
	match death.variant:
		"E":
			value = 10 if int(death.stage) <= 7 else (14 if int(death.stage) <= 12 else 20)
			chance = 0.10
		"S":
			value = 2
		"C":
			value = 1
			chance = 0.03
		"B":
			value = int({8:60,12:112,16:180}.get(int(death.stage),0))
			count = int({8:12,12:16,16:20}.get(int(death.stage),1))
			chance = 1.0
	var extra := int(rules.fountain_extra) if fountain_roll < float(rules.fountain_chance) else 0
	var scaled := (value + extra * (value / count)) * roundi(float(rules.coin_multiplier)*10.0)
	var total := scaled / 10 + int(rounding_roll < scaled % 10)
	count += extra
	var coins: Array[int] = []
	for i in range(count):
		coins.append(total / count + int(i < total % count))
	var hearts := (int(rules.heart_count) + (2 if death.variant == "B" else 0)) if chance == 1.0 or heart_roll < chance else 0
	return {"coins":coins,"hearts":hearts}
