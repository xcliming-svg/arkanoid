extends SceneTree
const Rules = preload("res://scripts/world/drop_rules.gd")
const Drops = preload("res://scripts/world/drop_world.gd")
const World = preload("res://scripts/world/combat_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DROP_ECONOMY_FAIL ",label)

func death(variant: String, stage: int, hp: int, id: int = 1, center: Vector2 = Vector2(50,50)) -> Dictionary:
	return {"variant":variant,"stage":stage,"coin":int(World.Profile.Data.stage(stage).boss.coin) if variant=="B" else hp,"instance_id":id,"center":center,"death_tick":0}

func rules(rank: int) -> Dictionary:
	return {"coin_multiplier":1.0+0.1*rank,"fountain_chance":0.06*rank,"fountain_extra":2,"heart_count":1+rank}

func total(coins: Array) -> int:
	var value := 0
	for coin in coins:
		value += int(coin)
	return value

func _boundaries() -> void:
	var cases: Array = []
	for hp in range(1,6):
		cases.append(["N",1,hp,hp,1,0.05])
	cases.append_array([["E",4,1,10,1,0.10],["E",7,5,10,1,0.10],["E",8,5,14,1,0.10],["E",12,5,14,1,0.10],["E",13,5,20,1,0.10],["E",16,5,20,1,0.10],["S",5,5,2,1,0.05],["C",5,5,1,1,0.03],["B",8,5,64,12,1.0],["B",12,5,116,16,1.0],["B",16,5,184,20,1.0]])
	for row in cases:
		var d := death(row[0],row[1],row[3])
		for rank in range(6):
			for forced in [false,true]:
				var extra := 2 if forced and rank > 0 else 0
				for rounding in range(10):
					var res := Rules.calculate(d,rules(rank),0.0,0.0 if forced else 1.0,rounding)
					var scaled := (int(row[3])+extra*floori(float(row[3])/float(row[4])))*(10+rank)
					var expected := floori(float(scaled)/10.0)+int(rounding < scaled%10)
					check(res.coins.size()==int(row[4])+extra and total(res.coins)==expected and int(res.coins.min())>=1,"coin arithmetic "+str(row)+" rank="+str(rank))
					check(int(res.hearts)==1+rank+(2 if row[0]=="B" else 0),"heart success count")
				var miss := Rules.calculate(d,rules(rank),float(row[5]),1.0,9)
				check(int(miss.hearts)==(3+rank if row[0]=="B" else 0),"heart probability boundary")
	var elite := Rules.calculate(death("E",4,10),rules(5),0.0,0.0,0)
	check(elite.coins == [15,15,15],"ST04 example")
	var boss := Rules.calculate(death("B",8,1),rules(5),0.0,0.0,0)
	check(boss.coins == [8,8,8,8,8,8,8,8,8,8,8,8,8,7] and boss.hearts==8,"ST08 example")
	for i in range(10):
		var result := Rules.calculate(death("N",1,1),rules(1),1.0,1.0,i)
		check(total(result.coins)==(2 if i==0 else 1),"rounding 0-9")

func _probability() -> void:
	const SAMPLE := 100000
	var observed := {}
	for row in [["N",1,0.05],["E",4,0.10],["S",5,0.05],["C",5,0.03],["B",8,1.0]]:
		var hits := 0
		for id in range(1,SAMPLE+1):
			var d := death(row[0],row[1],1,id)
			var result := Rules.roll(d,rules(0),1234)
			hits += int(result.hearts>0)
		var rate := float(hits)/SAMPLE
		observed["heart_"+String(row[0])] = rate
		check(absf(rate-float(row[2]))<=0.005,"heart rate "+str(row))
	for rank in range(6):
		var hits := 0
		for id in range(1,SAMPLE+1):
			var d := death("N",1,1,id)
			var result := Rules.roll(d,rules(rank),2345)
			hits += int(result.coins.size()==3)
		var rate := float(hits)/SAMPLE
		observed["fountain_"+str(rank)] = rate
		check(absf(rate-0.06*rank)<=0.005,"fountain rank "+str(rank))
	var hist: Array[int] = [0,0,0,0,0,0,0,0,0,0]
	for id in range(1,SAMPLE+1):
		var d := death("N",1,1,id)
		var bucket := Rules.stream(d,3456,"rounding").randi_range(0,9)
		hist[bucket] += 1
	var cumulative := 0
	for i in range(10):
		var rate := float(cumulative)/SAMPLE
		observed["rounding_"+str(i)] = rate
		check(absf(rate-float(i)/10.0)<=0.005,"rounding threshold "+str(i))
		cumulative += hist[i]
	var d := death("B",16,1,555)
	var first := Rules.roll(d,rules(5),9876)
	var visual := Rules.stream(d,9876,"visual")
	for i in range(500):
		visual.randf()
	check(first == Rules.roll(d,rules(5),9876),"reproduction and visual independence")
	print("DROP_PROBABILITY ",JSON.stringify({"samples_per_condition":SAMPLE,"rates":observed}))

func _trajectory() -> void:
	var world := Drops.new()
	world.reset()
	var d := death("N",1,1,1,Vector2(0,460))
	check(world.spawn(d,rules(0),1234,1024,480),"spawn near wall")
	check(not world.spawn(d,rules(0),1234,1024,480),"duplicate death rejected")
	var token: Dictionary = world.tokens[0]
	check(token.position==d.center and token.duration_ticks==27 and token.target_pos.x>=4.5 and token.target_pos.y==475.5,"initial position and 27 tick duration")
	for i in range(26):
		check(world.advance() and world.batch.is_empty(),"no early award")
	check(world.advance() and not world.batch.is_empty(),"arrival at tick 27")
	var batch := world.arrival()
	check(batch.coins==1 and batch.tokens[0].position==batch.tokens[0].target_pos,"exact wall arrival")
	check(not world.advance() and not world.approve(int(batch.id)+1,0),"unapproved batch guarded")
	check(world.approve(batch.id,0) and not world.approve(batch.id,0),"single approval")
	world.reset()
	d = death("B",16,5,1,Vector2(1024,0))
	check(world.spawn(d,rules(5),1234,1024,1500),"boss spawn")
	for t in world.tokens:
		check(t.duration_ticks==75 and t.delay_ticks<=15 and t.target_pos.x<=1019.5,"75 ticks plus delay")
	var ticks := 0
	while world.pending() and ticks < 90:
		if ticks in [0,6,7,14,15]:
			var expected_visible := 0
			for delayed_token in world.tokens:
				if int(delayed_token.delay_ticks) <= ticks:
					expected_visible += 1
			check(world.visible_tokens().size()==expected_visible,"boss group visibility tick "+str(ticks))
		check(world.advance(),"boss fall")
		if not world.batch.is_empty():
			check(world.approve(int(world.batch.id),float(world.batch.heal)),"boss approval")
		ticks += 1
	check(not world.pending() and ticks==90,"bounded settlement")
	var stats := world.accounting()
	check(stats.generated_coins==stats.paid_coins and stats.generated_heal==stats.effective_heal,"boss conservation")
	world.reset()
	for i in range(512):
		world.spawn(death("N",1,1,i+1),rules(0),1234,1024,480)
	check(world.tokens.size()>=512,"512+ tokens retained")
	var start := Time.get_ticks_usec()
	for i in range(90):
		world.advance()
		if not world.batch.is_empty():
			world.approve(int(world.batch.id),0.0)
	print("DROP_LOAD ",JSON.stringify({"tokens_generated":world.stats.generated_coin_tokens+world.stats.generated_heart_tokens,"simulation_ms":float(Time.get_ticks_usec()-start)/1000.0}))
	check(not world.pending(),"512+ tokens all processed")

func _heal_feedback() -> void:
	var drops := Drops.new()
	drops.reset()
	# A coin at a different wall position can be first in the same batch.
	var coin := {"kind":"coin","amount":1,"target_pos":Vector2(10,475.5),"boss":false}
	var heart := {"kind":"heart","amount":2,"target_pos":Vector2(300,476)}
	for step in [0,5,6]:
		drops.tick = step
		drops.batch = {"id":step+1,"coins":1,"heal":2,"tokens":[coin,heart]}
		check(drops.approve(step+1,1.5),"mixed arrival approved")
	var labels: Array[Dictionary] = []
	for effect in drops.effects:
		if effect.kind == "heal_text":
			labels.append(effect)
	check(labels.size()==2 and labels[0].position==heart.target_pos and labels[0].amount==3.0 and labels[1].amount==1.5,"six-tick heal feedback at heart position")
	check(drops.stats.paid_coins==3 and drops.stats.effective_heal==4.5 and drops.stats.excess_heal==1.5,"feedback grouping preserves payment")

func _model_world() -> void:
	var model := Model.new()
	model.activate("battle")
	model.set_health(95,100)
	var initial := model.snapshot()
	check(initial.coins==0,"fresh model zero coins")
	for bad in [[-1,0.0],[0,-1.0],[1,NAN],[1,INF]]:
		check(not model.apply_drop_rewards(bad[0],bad[1]).ok and model.snapshot()==initial,"reject atomically "+str(bad))
	var result := model.apply_drop_rewards(5,10.0)
	check(result.ok and result.actual_heal==5.0 and model.snapshot().coins==5 and model.snapshot().hp==100,"atomic clamp")
	var paid := model.snapshot()
	check(not model.apply_drop_rewards(2147483647,0.0).ok and model.snapshot()==paid,"overflow rejected atomically")
	check(model.apply_drop_rewards(0,2.0).ok and model.snapshot().hp==100,"full HP consume")
	model.set_interactive(false)
	check(not model.apply_drop_rewards(1,2).ok,"pause rejects payment")
	model.set_interactive(true)
	var world := World.new()
	var sink := func(amount: float) -> bool:
		var damage := model.apply_castle_damage(amount)
		return bool(damage.ok) and float(model.snapshot().hp)>0.0
	check(world.start(1,1234,sink),"world fixture starts")
	model.set_world_adapter(world.player.accept)
	world.advance_battle(model)
	var tree_tick := world.drops.tick
	var sim_tick := world.sim.now_tick
	model.activate("skill_tree")
	check(world.advance_battle(model)=="running" and world.drops.tick==tree_tick and world.sim.now_tick==sim_tick,"interactive tree freezes both clocks")
	model.activate("battle")
	var id: int = world.sim.unit_ids()[0]
	var victim := world.sim.unit(id)
	var center := victim.center()
	var hp: int = victim.stats.coin
	var before := int(model.snapshot().coins)
	world.sim.now_tick = int(world.sim.profile.boss_at_tick)-1
	check(world.sim.hit(id,100000.0,"physical",true),"actual death event")
	check(not world.sim.hit(id,100000.0,"physical",true),"dead unit cannot hit twice")
	check(world.advance_battle(model)=="running" and not world.sim.ended and world.sim.boss_id>0,"V2 transition preserves drop")
	check(world.sim.hit(world.sim.boss_id,10000,"physical",false),"V2 boss kill")
	check(world.advance_battle(model)=="running" and world.sim.ended and model.snapshot().settling,"last tick death enters settlement")
	check(world.drops.tokens[0].start_pos==center and int(world.drops.tokens[0].amount)==hp and model.snapshot().coins==before,"actual death copied and not paid immediately")
	var elapsed := world.drops.tick
	model.set_interactive(false)
	world.advance_battle(model)
	check(world.drops.tick==elapsed,"settlement pause")
	model.set_interactive(true)
	var status := "running"
	for i in range(90):
		status = world.advance_battle(model)
		if status!="running":
			break
	check(status=="settled" and model.snapshot().coins==before+hp+12 and not world.drops.pending(),"settlement pays real kill")
	check(world.drops.stats.paid_coins==hp+12,"settlement accounting")
	model.set_world_adapter(Callable())
	world.clear()
	check(not world.drops.pending() and world.drops.stats.paid_coins==0,"world reset")
	model.end_battle()
	check(not model.apply_drop_rewards(1,2).ok,"ended reward rejected")

func _defeat_on_arrival() -> void:
	var model := Model.new()
	model.activate("battle")
	var world := World.new()
	var sink := func(_amount: float) -> bool:
		return false
	check(world.start(8,1234,sink),"defeat fixture starts")
	model.set_world_adapter(world.player.accept)
	check(model.apply_drop_rewards(7,0.0).ok,"earlier payment before defeat")
	var event := death("B",8,1,-1,Vector2(50,460))
	check(world.drops.spawn(event,rules(0),1234,1024,480),"boss tokens before defeat")
	for i in range(26):
		check(world.drops.advance() and world.drops.batch.is_empty(),"no early boss payment")
	# First group arrives on the next step, the other groups are still airborne.
	model.set_health(0.0,100.0)
	check(world.advance_battle(model)=="defeat","zero HP takes priority over arrivals")
	var state := model.snapshot()
	var ledger := world.drops.accounting()
	check(state.hp==0.0 and state.coins==7,"no revival or lethal-tick credit")
	check(not world.drops.pending() and ledger.discarded_coins==64 and ledger.discarded_heal==6,"discard both arrived and airborne rewards")
	model.set_world_adapter(Callable())
	world.clear()

func _textures() -> void:
	for key in ["normal","fire","ice","explosion","coin","heart"]:
		var path := "res://local/drop_economy/"+String(key)+".png"
		var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		var expected := Vector2(9,9) if key=="coin" else (Vector2(9,8) if key=="heart" else Vector2(7,7))
		check(texture!=null and texture.get_size()==expected,"texture imported "+key)

func _run() -> void:
	_boundaries()
	_probability()
	_trajectory()
	_heal_feedback()
	_model_world()
	_defeat_on_arrival()
	_textures()
	print("DROP_ECONOMY checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_DROP_ECONOMY_OK")
	quit(0 if failures==0 else 1)
