extends SceneTree
const Data = preload("res://scripts/world/campaign_data.gd")
const Layout = preload("res://scripts/world/legion_layout.gd")
const World = preload("res://scripts/world/combat_world.gd")
const Sim = World.Sim
const Model = World.Model
const Runtime = Sim.Runtime
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("CAMPAIGN_FAIL ",label)

func _initialize() -> void:
	_run.call_deferred()

func _sink(_amount: float) -> bool:
	return true

func _boss(n: int) -> Sim:
	var s := Sim.new()
	check(s.start(n,42,_sink),"start")
	s.now_tick = s.profile.boss_at_tick-1
	check(s.step() and s.boss_id>0 and s.display_seconds()==0 and s.unit(s.boss_id).rect.position.y==0,"transition S%d"%n)
	return s

func _wave(n: int, key: String, at: int = -1) -> Sim:
	var s := Sim.new()
	s.start(n,42,_sink)
	for r in World.Profile.requests(n,42):
		if r.formation==key and (at<0 or r.scheduled_tick==at*60):
			s._queue.clear()
			s._queue.append(r)
			s._cursor=s._schedule.size()
			s.now_tick=r.scheduled_tick
			s._admit()
			break
	return s

func _data() -> void:
	check(Data.ensure() and Data.ticks(1.1)==66 and Data.ticks(0.951)==58,"loader/ticks")
	var root_text := FileAccess.get_file_as_string(Data.SOURCE)
	check(Data.validate_text(root_text)=="","original JSON text")
	check(Data.validate_text('{"catalog":{"1":{},"1":{}}}').contains("duplicate key 1"),"duplicate catalog ID")
	check(Data.validate_text('{"catalog":{"1":{},"\\u0031":{}}}').contains("duplicate key 1"),"escaped duplicate catalog ID")
	check(Data.validate_text('{"version":2,"version":2}').contains("duplicate key version"),"duplicate root field")
	check(not Data.validate_text('{"a":{"id":1},"b":{"id":2},"c":"{\\\"id\\\":3}"}').contains("duplicate key"),"repeated nested keys and quoted braces")
	check(Layout.roll(42,1,19)==4 and Layout.roll(42,1,45)==25 and Layout.roll(42,3,22)==20,"seed boundary")
	var counts := {}
	var num := 0
	var alts := 0
	var changed := 0
	var seconds := 0
	var coins := 0
	var units := 0
	for n in range(1,17):
		var s := Data.stage(n)
		var rows := World.Profile.requests(n,42)
		var subtotal := 0
		seconds += int(s.boss_at_s)
		var work := 0.0
		for i in rows.size():
			var r := rows[i]
			var w: Dictionary = s.waves[i]
			var k: String = w.layout[0]
			var base := Layout.expand(w,w.layout,Data.shapes(s.season),s.field_width_px,s.wall_y-64)
			if w.chance_pct>0:
				alts += 1
				var alt := Layout.expand(w,Layout.other(w.layout),Data.shapes(s.season),s.field_width_px,s.wall_y-64)
				check(alt.composition==base.composition,"alt composition")
			num += 1
			units += base.units.size()
			changed += int(r.layout!=w.layout)
			counts[k] = int(counts.get(k,0))+1
			check(r.scheduled_tick==w.at_s*60 and r.initial_count==base.units.size(),"reservation")
			for u: Dictionary in base.units:
				var id := str(u.id)
				if u.variant=="E":
					subtotal += int(s.elite[id].coin)
					work += s.elite[id].hp
				elif u.variant=="S":
					subtotal += 4
					work += 5*s.ref_attack
				else:
					var normal: Dictionary = s.normal[id]
					subtotal += int(normal.coin)
					work += (normal.hp+normal.barrier_hp)/(0.7 if Data.catalog(u.id).resist=="physical" else 1.0)
				if u.side==-1:
					var pair: Dictionary = base.units[u.pair+1]
					check(pair.id==u.id and pair.rect.position.y==u.rect.position.y and pair.rect.end.x+u.rect.position.x==s.field_width_px,"mirror")
		check(absf(work/s.ref_attack/s.boss_at_s-s.hits_s)<0.00051,"hits/s S%d"%n)
		coins += floori(subtotal*s.normal_coin_scale)+int(s.boss.coin)
	check(num==506 and alts==306 and units==17030 and changed==97 and seconds==9420 and coins==165850,"campaign totals")
	check(counts=={"M":10,"W":9,"D":24,"P":50,"V":43,"L":43,"R":88,"X":52,"H":28,"G":27,"E":120,"S":12},"formations")
	print("CAMPAIGN_INPUT ",num,"+",alts," units=",units," coins=",coins," changed=",changed)
	for i in 15:
		var copy := Data._root.duplicate(true)
		var a: Dictionary = copy.stages[0]
		match i:
			0: copy.version=1
			1: a.waves[1].at_s=0
			2: a.waves[0].slots.a=49
			3: a.waves[0].layout="E0"
			4: copy.shapes["1"]["M0"].append(copy.shapes["1"]["M0"][0])
			5: copy.stages[5].bullet_limit=1
			6: a.normal["1"].hp=-1
			7: a.normal["1"].effect="unknown"
			8: a.normal_coin_scale=1.00001
			9: a.waves[0].slots.a=1.5
			10: copy.stages[9].boss.params.guard_id=1
			11: copy.stages[13].bullet_limit=4
			12: copy.stages[10].boss.params.limit=2
			13: copy.stages[15].normal["33"].interval_s=1
			14: a.ref_castle_hp=0
		check(Data.validate(copy)!="","reject corrupt field %d"%i)

func _transition() -> void:
	var s := Sim.new()
	s.start(1,42,_sink)
	s.step()
	s.now_tick=10799
	check(s.display_seconds()==1 and s.activate_blockade(3),"T-1")
	s.hit(s.unit_ids()[0],1000,"physical",true)
	s._projectiles.append({"position":Vector2.ZERO,"velocity":Vector2.DOWN,"radius":5,"id":1,"damage":1,"expires":20000})
	s.step()
	check(s.now_tick==10800 and s.display_seconds()==0 and s.active_count()==1 and s.pending_count()==0 and s.projectile_count()==0 and s.blockade_active() and s.metrics.kills==1 and s.drain_deaths().size()==1,"T cleanup")
	for i in 36000:
		s.step()
		if i==59:
			check(s.display_seconds()==1,"T+60")
	check(not s.ended and s.display_seconds()==600,"unlimited")
	s.clear()
	var w := World.new()
	var model := Model.new()
	model.activate("battle")
	w.start(1,42,_sink)
	w.sim.now_tick=10799
	w.player._add(Vector2(100,320),Vector2.UP*100,4,1,10,0,"",{},0)
	w.player.aim=Vector2(5,6)
	w.player.burns[999]={"end":0}
	model.set_interactive(false)
	check(w.advance_battle(model)=="running" and w.sim.now_tick==10799,"pause T")
	model.set_interactive(true)
	w.advance_battle(model)
	check(w.player.balls.size()==1 and w.player.aim==Vector2(5,6) and w.player.burns.is_empty(),"ball marks")
	w.clear()

func _ordinary() -> void:
	for alive in [true,false]:
		var s := _wave(8,"H",170)
		var healer: Runtime
		var front: Array[Runtime] = []
		var counts := {}
		for id in s.unit_ids():
			var u := s.unit(id)
			counts[u.definition.id]=int(counts.get(u.definition.id,0))+1
			if u.definition.id==27:
				healer=u
			if u.definition.id==20 and s._legions[0].front_ids.has(id) and absf(u.center().x-640)<=64:
				front.append(u)
		check(counts=={27:1,20:16,6:16} and front.size()==4,"H0 composition")
		for u in front:
			s.hit(u.instance_id,10,"physical",true)
			s.hit(u.instance_id,10,"physical",false)
			check(is_equal_approx(u.innate_barrier_hp,3) and is_equal_approx(u.hp,15),"20 front/side")
		s.now_tick=healer.next_ability_tick
		if not alive:
			s.hit(healer.instance_id,9999,"fire",false)
		s.step()
		for u in front:
			check(is_equal_approx(u.hp,16.1 if alive else 15.0) and u.innate_barrier_hp==3,"heal order")
		s.clear()
	var split := _wave(5,"S")
	for id in split.unit_ids():
		var u := split.unit(id)
		if u.variant!="S":
			continue
		var pos := u.rect
		check(u.hp==36 and u.innate_barrier_hp==0,"split hp")
		split.hit(id,10000,"physical",true)
		split.step()
		for child_id in split.unit_ids():
			var c := split.unit(child_id)
			if c.parent_id==id:
				check(pos.encloses(c.rect) and c.hp==12 and c.definition.id==u.definition.id and is_equal_approx(c.stats.damage,u.stats.damage*0.65),"child")
				split.hit(child_id,1000,"physical",true)
		split.step()
		var deaths := split.drain_deaths()
		check(deaths.size()==3 and deaths[0].coin+deaths[1].coin+deaths[2].coin==4 and split.metrics.split_children==2,"split once")
	split.clear()
	var elite := _wave(5,"E",86)
	for id in elite.unit_ids():
		var e := elite.unit(id)
		if e.variant=="E":
			check(e.definition.id==12 and elite.hit(id,1e6,"physical",true) and elite.boss_id==0,"S05 elite")
	elite.now_tick=21599
	elite.step()
	check(elite.unit(elite.boss_id).definition.id==17,"S05 boss")
	elite.clear()

func _patterns() -> void:
	for n in range(1,17):
		var s := _boss(n)
		var b := s.unit(s.boss_id)
		var guards := s._guards.size()
		check(guards==(2 if n in [8,10,11,12,14,16] else 0),"guard count")
		var observed := {}
		for i in 2400:
			if i==1200:
				s.hit(b.instance_id,b.stats.max_hp*0.8,"physical",false)
				check(b.boss_phase_two and not b.dead,"half %d"%n)
			s.step()
			if s._cycle>0:
				observed[s._cycle]=true
			if s._capacity()<0:
				check(false,"cap")
				break
		check(observed.size()>=5 and not s.ended,"production S%d"%n)
		s.hit(b.instance_id,1e8,"physical",false)
		s.step()
		var events := s.drain_deaths()
		check(s.outcome=="boss_defeated" and s.active_count()==0 and s.projectile_count()==0 and events.size()==1 and events[0].coin==b.stats.coin,"victory")
		var rules := {"coin_multiplier":1,"fountain_chance":0,"fountain_extra":2,"heart_count":1}
		var reward := World.Drops.Rules.roll(events[0],rules,42)
		check(reward.hearts==3 and s.drain_deaths().is_empty(),"D6 S%d"%n)
		s.clear()

func _run() -> void:
	_data()
	_transition()
	_ordinary()
	_patterns()
	_edges()
	_elites()
	_boss_contracts()
	_extra_boundaries()
	_support_and_ordinary_edges()
	_normal_motion_contracts()
	_owner_and_motion_edges()
	print("CAMPAIGN checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_CAMPAIGN_V2_OK")
	quit(int(failures>0))
func _edges() -> void:
	var s := _boss(5)
	var b := s.unit(s.boss_id)
	s.hit(b.instance_id,b.stats.max_hp*0.2,"physical",false)
	s.hit(b.instance_id,b.stats.max_hp*0.4,"physical",false)
	check(s._adds==2,"D1 two thresholds")
	s.step()
	check(s.active_count()==3 and s._adds==1,"D1 pair")
	s.hit(s.unit_ids()[1],1e7,"physical",false)
	s.step()
	check(s.active_count()==2 and s._adds==1,"D1 one place")
	s.hit(b.instance_id,1e7,"fire",false)
	s.step()
	check(s._adds==0 and s.active_count()==0,"D1 cleanup")
	s.clear()
	for n in [10,11,12]:
		s=_boss(n)
		b=s.unit(s.boss_id)
		s.hit(b.instance_id,b.stats.max_hp*0.6,"physical",false)
		for i in 360:
			s.step()
		if n==10:
			check(is_equal_approx(b.attack_buff,0.15),"D2 support")
		if n==11:
			check(is_equal_approx(b.innate_barrier_hp,b.stats.max_hp*0.05),"D2 return shield")
		if n==12:
			check(is_equal_approx(b.temp_barrier_hp,b.stats.max_hp*0.02),"D2 ward")
		s.hit(s._guards[0],1e6,"fire",false)
		check(b.attack_buff==0 and s._guards.size()==1 and not s.drain_deaths()[0].eligible,"D2 one guard")
		if n==12:
			check(b.temp_barrier_hp>0,"D2 keep ward")
		if n==11:
			check(b.innate_barrier_hp>0,"D2 keep shield")
			s.hit(b.instance_id,b.innate_barrier_hp,"physical",false)
		for i in 360:
			s.step()
		check(b.temp_barrier_hp==0 and b.innate_barrier_hp==0,"D2 no refresh")
		s.hit(s._guards[0],1e6,"fire",false)
		check(n!=10 or b.stop_expiry==s.now_tick+90,"D2 last guard stun")
		s.clear()
	s=_boss(9)
	b=s.unit(s.boss_id)
	b.rect.position.y=s.profile.wall_top-b.stats.attack_range_px-b.size
	s.step()
	var e: Dictionary = s._boss_events[0]
	var due: int = e.due
	var angles := [e.shots[0].angle,e.shots[1].angle]
	check(angles==[-14.0,14.0] and e.shots[0].position.x==b.center().x-64,"S09 origins")
	s.hit(b.instance_id,b.hp*0.55,"fire",false)
	s.now_tick=due
	for i in range(s.profile.bullet_limit-1):
		s._fire([s._shot(b,0)])
	for i in 5:
		s.step()
	check(s._cycle==0 and s._boss_events.size()==1 and s.projectile_count()==s.profile.bullet_limit-1,"D4 no partial or duplicate")
	s._projectiles.pop_back()
	s.step()
	check(s._cycle==1 and s.projectile_count()==s.profile.bullet_limit and b.next_attack_tick==due+5+b.period_ticks() and s._projectiles[-1].angle==angles[1],"D4 actual launch")
	s.clear()
	s=_boss(6)
	b=s.unit(s.boss_id)
	var central := s._shot(b,0)
	central.split=true
	for i in range(s.profile.bullet_limit-1):
		s._fire([s._shot(b,0)])
	check(not s._fire([central]),"D5 needs two")
	s._projectiles.pop_back()
	check(s._fire([central]) and s._capacity()==0,"D5 reserve")
	var shot := s._projectiles[-1]
	shot.position.y=shot.split_y-0.1
	var pos: Vector2=shot.position
	s._advance_projectiles([{"from":pos,"to":pos,"radius":4}])
	check(s._capacity()==2 and s.metrics.intercepted==1,"D5 interception")
	s._fire([central])
	shot=s._projectiles[-1]
	shot.position.y=shot.split_y-0.1
	s._advance_projectiles([])
	check(s._capacity()==0 and s._projectiles[-1].angle==12 and s._projectiles[-2].angle==-12 and is_equal_approx(s._projectiles[-1].damage,b.stats.damage*0.6),"D5 child handoff")
	s.clear()
	s=_boss(16)
	b=s.unit(s.boss_id)
	s._wall_sink=func(_amount: float)->bool:return false
	shot=s._shot(b,0)
	shot.position.y=s.profile.wall_top-9
	s._fire([shot])
	s.step([{"instance_id":b.instance_id,"amount":1e6}])
	check(s.outcome=="defeat" and s.metrics.boss_kills==0 and s.drain_deaths().is_empty(),"D6 simultaneous loss")
	s.clear()
	var drops := World.Drops.new()
	drops.reset()
	var rules := {"coin_multiplier":1.0,"fountain_chance":0,"fountain_extra":2,"heart_count":1}
	for i in [1,2]:
		drops.spawn({"instance_id":i,"stage":8,"variant":"N","coin":2,"center":Vector2.ZERO},rules,42,1280,608,19976)
		check(drops.stats.generated_coins==(3 if i==1 else 7),"fixed point")
	check(drops.coin_remainder==9904,"fraction")
	drops.spawn({"instance_id":3,"stage":8,"variant":"B","coin":64,"center":Vector2.ZERO},rules,42,1280,608,19976)
	check(drops.coin_remainder==9904 and drops.stats.generated_coins==71,"boss independent")
	drops.spawn({"instance_id":4,"stage":8,"variant":"G","coin":10,"center":Vector2.ZERO},rules,42,1280,608,19976)
	check(drops.stats.generated_coins==71,"guard excluded")

func _elites() -> void:
	var visited := {}
	for n in range(2,17):
		var s := Sim.new()
		s.start(n,42,_sink)
		for r in s._schedule:
			if r.formation!="E" or visited.has(r.slots.c):
				continue
			s._queue.clear()
			s._queue.append(r)
			s._admit()
			var u: Runtime
			for id in s.unit_ids():
				if s.unit(id).variant=="E":
					u=s.unit(id)
					break
			var key := u.definition.id
			visited[key]=true
			var hp := u.hp
			match key:
				3,12:
					u.rect.position.y=s.profile.stop_y-u.size
					u.windup_end=s.now_tick
					var damage := float(u.stats.damage)
					wall_test_damage=0
					s._wall_sink=_track
					s._attacks()
					if key==3:
						check(u.follow_tick==54,"E03 delay")
						s.now_tick=54
						s._attacks()
					else:
						check(u.stop_expiry==84,"E12 stun")
					check(is_equal_approx(wall_test_damage,damage*1.4),"elite melee")
				10,23:
					s._advance()
					var initial := u.rect.position.y
					check(u.charge_start==54 if key==10 else u.charge_start>=0,"elite dash")
					s.now_tick=u.charge_start
					for i in 66:
						s._advance()
						s.now_tick+=1
					check(absf(u.rect.position.y-initial-48)<0.01,"elite distance")
					if key==23:
						s._attacks()
						check(s.projectile_count()==1 and s._projectiles[0].velocity.y==170,"E23 shot")
				14:
					s.hit(u.instance_id,10,"physical",true)
					check(is_equal_approx(hp-u.hp,7),"E14")
				17,29,21:
					s.hit(u.instance_id,hp*0.51,"physical",false)
					s._attacks()
					s.hit(u.instance_id,1,"fire",false)
					s._attacks()
					check((s.projectile_count()==2 and s._projectiles[0].angle==(-10 if key==17 else -12)) if key!=21 else is_equal_approx(u.innate_barrier_hp,hp*0.1-1),"elite threshold %d"%key)
				24:
					s.hit(u.instance_id,hp*0.6,"fire",false)
					s._advance()
					check(absf(u.motion.y-r.speed_px_s*1.2/60.0)<0.001,"E24")
				31,36:
					var target := s.unit(s.unit_ids()[0])
					if target==u:
						target=s.unit(s.unit_ids()[1])
					target.rect.position=u.rect.position+Vector2(72,0)
					s._refresh_auras()
					check(is_equal_approx(target.attack_buff if key==31 else target.speed_buff,0.1),"elite aura")
					s.stop(u.instance_id,60)
					check(target.attack_buff==0 and target.speed_buff==0,"aura stop")
				37:
					for i in 5:
						s.hit(u.instance_id,1,"physical",false)
					check(u.hit_chain==0 and u.exposed_until==120 and is_equal_approx(hp-u.hp,5.6),"D3 exposure")
					s.now_tick=120
					for i in 3:
						s.hit(u.instance_id,1,"physical",false)
					check(u.exposed_until==240,"D3 repeat")
			s._units.clear()
			s._legions.clear()
			s._projectiles.clear()
			s.now_tick=0
		s.clear()
	check(visited.size()==12,"12 elites")

var wall_test_damage := 0.0
func _track(amount: float) -> bool:
	wall_test_damage+=amount
	return true

# Assert the exact before/after attack contracts in addition to continuous stepping.
func _boss_contracts() -> void:
	for n in range(1,17):
		for late in [false,true]:
			var s := _boss(n)
			var b := s.unit(s.boss_id)
			var p: Dictionary = b.stats.params
			b.rect.position.y = s.profile.wall_top-b.stats.attack_range_px-b.size
			if late:
				s.hit(b.instance_id,b.hp*0.65,"physical",false)
			if n==8 and late:
				var y := b.rect.position.y
				for frame in 126:
					s.step()
				check(is_equal_approx(b.rect.position.y-y,96) and b.period_ticks()==Data.ticks(b.stats.period_s*0.82),"S08 dash")
			if n==4:
				s._cycle=1 if late else 2
			if n in [6,13,15]:
				s._cycle=1
			if b.windup_end<0:
				s._boss_attacks()
			var due := b.windup_end
			if n!=8:
				check(due-s.now_tick>=60,"warning S%d"%n)
			var start := b.rect.position.y
			var first_shot := s._next_projectile
			while s._next_projectile==first_shot and s.now_tick<due+5:
				s.step()
			var fired := s.projectile_count()
			match n:
				1:
					check(fired==1,"S01 first")
					for i in 56:
						s.step()
					check(s.projectile_count()==1,"S01 delay")
					s.step()
					check(s.projectile_count()==(2 if late else 1),"S01 second")
				2,13:
					var distance := (128 if late else 64) if n==2 else 80
					check(absf(b.rect.position.y-start-distance)<0.02,"dash %d"%n)
					check(fired==((5 if late else 3) if n==13 else 1),"dash shots")
					for i in Data.ticks(p.return_s):
						s.step()
					check(is_equal_approx(b.rect.position.y,start),"return %d"%n)
				3,14:
					var hp := b.hp
					s.hit(b.instance_id,10,"physical",true)
					check(is_equal_approx(hp-b.hp,10 if late else (4 if n==3 else 5.5)),"front reduction")
					check(not late or b.exposed_until==due+(120 if n==3 else 144),"open")
					if n==14:
						check(fired==5,"S14 3+2")
				4:
					check(fired==3 and s._projectiles[-1].angle==16 and (not late or b.exposed_until==due+108),"S04 extra")
				5:
					check(s.active_count()==1 if not late else s.active_count()>=3,"S05 summons")
				6:
					check(fired==1 and s._projectiles[0].split,"S06 split")
				7:
					check(b.shield_generation==(2 if late else 1),"S07 generation")
					s.hit(b.instance_id,b.innate_barrier_hp,"fire",false)
					check((b.exposed_until==s.now_tick+120)==late,"S07 opening")
				8:
					check(fired==2 and s._guards.size()==2,"S08 guard")
				9:
					check(fired==2 and s._projectiles[0].angle==-14,"S09 inward")
					s._telegraph(b)
					check(s._boss_events[0].shots[0].angle==(14 if late else -14),"S09 alternating")
				10:
					check(is_equal_approx(s._projectiles[0].damage,b.stats.damage*1.15),"S10 damage")
				11:
					check(fired==3 and s._guards.size()==2,"S11 shots")
				12:
					while s.now_tick < b.entered_tick+180:
						s.step()
					s.hit(b.instance_id,b.temp_barrier_hp,"fire",false)
					check((b.exposed_until==s.now_tick+120)==late,"S12 exposure")
				15:
					var center: Dictionary = s._projectiles[1]
					check(center.delay==18 and not s._projectiles[0].has("delay"),"S15 center")
					center.position.y=s.profile.wall_top-9
					var point: Vector2 = center.position
					s._advance_projectiles([] if late else [{"from":point,"to":point,"radius":5}])
					check(s._basic_delay==(18 if late else 0),"S15 wall only")
				16:
					check(fired==(1 if late else 6),"S16 first")
					check(late or b.windup_end>=0 and s._cycle==0,"S16 pending main body")
					s.hit(s._guards[0],1e7,"physical",false)
					for i in 95:
						s.step()
					check(s.projectile_count()==fired,"S16 gap")
					s.step()
					check(s.projectile_count()==fired+(3 if late else 1),"S16 second")
					check(s._cycle==1 and (late or b.next_attack_tick==s.now_tick-1+b.period_ticks()),"S16 period actual body")
					s.hit(s._guards[0],1e7,"physical",false)
					s.hit(b.instance_id,b.hp*0.8,"physical",false)
					var next := s._next_projectile
					for i in 72:
						s.step()
					check(s._next_projectile==next,"S16 extra delay")
					s.step()
					check(s._next_projectile==next+1 and s._guards.is_empty(),"S16 extra once")
			s.clear()
	var model := Model.new()
	model.activate("battle")
	model.delay_main(18)
	model.delay_main(18)
	check(is_equal_approx(model._basic_time,-0.3) and model._aux_time==0.0,"main only nonstacking")

func _extra_boundaries() -> void:
	var s := _wave(15,"X")
	var origins := {}
	for id in s.unit_ids():
		origins[id] = s.unit(id).rect.position.x
	for i in 27:
		s.step()
	var moved := false
	for id in s.unit_ids():
		var u := s.unit(id)
		if u.side!=0 and u.role_slot in ["a","b"]:
			moved = moved or absf(u.rect.position.x-origins[id])>0.1
			check(u.rect.end.x<=s.profile.field_width*0.5 if u.side<0 else u.rect.position.x>=s.profile.field_width*0.5,"X wing half")
	check(moved,"X 48/48 moves without evasive unit")
	s.clear()
	s = _boss(8)
	var b := s.unit(s.boss_id)
	b.rect.position.y = s.profile.wall_top-b.stats.attack_range_px-b.size
	for id in s._guards:
		var g := s.unit(id)
		g.rect.position.y=b.center().y-g.size*0.5
		check(s._eligible(g),"S08 attacking guard shared range")
		s.stop(id,120)
		check(not s._eligible(g),"S08 paused guard")
	s.clear()
	s = _boss(16)
	b = s.unit(s.boss_id)
	b.rect.position.y=s.profile.wall_top-b.stats.attack_range_px-b.size
	s._boss_attacks()
	var due := b.windup_end
	var ids := s._guards.duplicate()
	for id in ids:
		s.hit(id,1e7,"physical",false)
	while s.now_tick<=due:
		s.step()
	check(s.projectile_count()==1 and s._cycle==1 and b.next_attack_tick==due+b.period_ticks(),"S16 dead guards no empty volley")
	s.clear()
	s = _boss(16)
	b = s.unit(s.boss_id)
	b.rect.position.y=s.profile.wall_top-b.stats.attack_range_px-b.size
	s._boss_attacks()
	due=b.windup_end
	s.stop(s._guards[0],1)
	while s.now_tick<=due:
		s.step()
	check(s.projectile_count()==3 and s._cycle==0,"S16 stopped guard cannot restore canceled shots")
	s.clear()
	s = _wave(5,"S")
	for id in s.unit_ids():
		var u := s.unit(id)
		if u.variant=="S":
			u.rect.position.y=s.profile.blockade_y+32
			s.activate_blockade(1.0)
			s.hit(id,1e6,"physical",false)
			break
	s._enter_splits()
	check(s._splits.size()==1 and s.metrics.split_children==0,"split children not exempt")
	s._blockade_until=s.now_tick
	s._enter_splits()
	check(s._splits.is_empty() and s.metrics.split_children==2,"split pair after blockade")
	s.clear()

# Restore V1-independent behavioral regression coverage with V2 numeric data.
func _plain(s: Sim, id: int, at: Vector2, side: int = 0, pair: int = 0) -> Runtime:
	var u := s._spawn_special(id,"N",32,at+Vector2(16,16),side)
	u.legion_id=1
	u.pair=pair
	return u

func _support_and_ordinary_edges() -> void:
	for role in [27,40,33,34,39,42,46]:
		var s := Sim.new()
		check(s.start(16,42,_sink),"support start")
		s._queue.clear()
		s._cursor=s._schedule.size()
		var caster := _plain(s,role,Vector2(512,192))
		var targets: Array[Runtime] = []
		for y in range(-3,4):
			for x in range(-3,4):
				if x==0 and y==0 or Vector2(x*32,y*32).length()>caster.stats.get("radius_px",caster.stats.heal_range_px):
					continue
				var u := _plain(s,20,Vector2(512+x*32,192+y*32))
				u.hp=float(u.stats.max_hp)*(0.2+0.005*targets.size())
				targets.append(u)
		var limit := int(caster.stats.max_targets)
		check(targets.size()>limit,"support test exceeds target cap")
		var prior := targets.map(func(t: Runtime) -> float: return t.hp)
		s.now_tick=180
		s._refresh_auras()
		s._support()
		for i in targets.size():
			var u := targets[i]
			var expected := i<limit
			match role:
				27,40:
					check(is_equal_approx(u.hp,prior[i]+(u.stats.max_hp*0.05 if expected else 0.0)) and u.innate_barrier_hp==u.stats.innate_barrier_hp,"heal cap/order")
				33:
					check(is_equal_approx(u.attack_buff,0.15 if expected else 0.0),"attack aura cap")
				34,46:
					check(is_equal_approx(u.defense_buff,0.15 if expected else 0.0),"defense aura cap")
				39:
					check(is_equal_approx(u.temp_barrier_hp,u.stats.max_hp*0.15 if expected else 0.0),"temporary barrier cap")
				42:
					check(is_equal_approx(u.speed_buff,0.15 if expected else 0.0),"speed aura cap")
		check(caster.hp==caster.stats.max_hp and caster.temp_barrier_hp==0 and caster.attack_buff==0 and caster.speed_buff==0 and caster.defense_buff==0,"support self excluded")
		s.stop(caster.instance_id,180)
		for u in targets:
			check(u.attack_buff==0 and u.defense_buff==0 and u.speed_buff==0,"stopped aura removed")
			if role==39:
				u.expire(360)
				check(u.temp_barrier_hp==0,"barrier expiry")
		s.clear()
	var s := Sim.new()
	s.start(16,42,_sink)
	s._queue.clear()
	s._cursor=s._schedule.size()
	var self_heal := _plain(s,26,Vector2(512,896))
	self_heal.hp=30
	s.now_tick=180
	s._support()
	check(is_equal_approx(self_heal.hp,31.8) and s._eligible(self_heal),"self heals and melee")
	var shield := _plain(s,14,Vector2(640,128))
	var distance := Vector2(32,0)
	_plain(s,34,shield.rect.position-distance)
	_plain(s,46,shield.rect.position+distance)
	s._refresh_auras()
	check(is_equal_approx(shield.defense_buff,0.15),"same defense aura nonstack")
	shield.temp_barrier_hp=2.0
	shield.barrier_expiry=450
	var original := shield.hp
	s.hit(shield.instance_id,20.0,"physical",true)
	check(is_equal_approx(shield.hp,original-1.9) and shield.temp_barrier_hp==0 and shield.innate_barrier_hp==0,"layer ordering")
	s.clear()
	s=Sim.new()
	s.start(16,42,_sink)
	s._queue.clear()
	s._cursor=s._schedule.size()
	var y: float = float(s.profile.wall_top)-Data.stage(16).normal["44"].attack_range_px-32.0
	var a := _plain(s,44,Vector2(920,y),-1,1)
	var b := _plain(s,44,Vector2(1096,y),1,1)
	var c := _plain(s,44,Vector2(824,y),-1,2)
	var d := _plain(s,44,Vector2(1192,y),1,2)
	s._attacks()
	check(a.windup_end==b.windup_end and a.windup_end>0 and c.windup_end<0 and d.windup_end<0,"inside pair first")
	s.now_tick=41
	s._attacks()
	check(c.windup_end<0 and d.windup_end<0,"pair delay 41")
	s.now_tick=42
	s._attacks()
	check(c.windup_end==d.windup_end and c.windup_end>42,"pair delay 42")
	s.now_tick=a.windup_end
	for i in range(s.profile.bullet_limit-1):
		s._fire([s._shot(c,0)])
	s._attacks()
	check(s.projectile_count()==s.profile.bullet_limit-1 and a.windup_end>=0 and b.windup_end>=0,"ordinary pair waits whole")
	s._projectiles.pop_back()
	s._attacks()
	check(s.projectile_count()==s.profile.bullet_limit and a.windup_end<0 and b.next_attack_tick==s.now_tick+b.period_ticks(),"ordinary pair actual launch")
	s.hit(a.instance_id,1e7,"fire",false)
	check(s.projectile_count()==s.profile.bullet_limit,"launched shots survive owner")
	s.clear()

func _normal_motion_contracts() -> void:
	for id in [10,13,23,43]:
		var s := Sim.new()
		s.start(16,42,_sink)
		s._queue.clear()
		s._cursor=s._schedule.size()
		var request := World.Profile.requests(16,42)[0].duplicate(true)
		request.formation="V"
		request.layout="V0"
		request.speed_px_s=30.0
		request.depth_px=160
		request.nominal_cells=2
		request.front_indices=[0]
		request.units=[{"id":id,"variant":"N","size":32,"squad":0,"rect":Rect2(512,128,32,32),"x":512,"y":128,"side":0},
			{"id":id,"variant":"N","size":32,"squad":0,"rect":Rect2(608,64,32,32),"x":608,"y":64,"side":1}]
		s._queue.append(request)
		s._admit()
		var lead := s.unit(s.unit_ids()[0])
		var follow := s.unit(s.unit_ids()[1])
		s.step()
		check(lead.charge_start==48 and follow.charge_start<0 and follow.next_ability_tick==48,"V lead warning")
		for i in 47:
			s.step()
		var before := lead.rect.position.y
		s.step()
		check(follow.charge_start==96 and lead.motion.y>0,"V 48 tick offset")
		for i in 65:
			s.step()
		check(absf(lead.rect.position.y-before-64)<0.01 and lead.charge_lead>0.0,"V 66 ticks 64px")
		s.step()
		check(lead.motion.y==0 and lead.charge_lead>0,"V waits lead")
		s.clear()
	var s := _wave(5,"X")
	var moved := false
	for i in 20:
		s.step()
	for id in s.unit_ids():
		var u := s.unit(id)
		if u.side==-1 and u.role_slot in ["a","b"]:
			var right: Runtime
			for other in s.unit_ids():
				var v := s.unit(other)
				if v.pair==u.pair and v.side==1:
					right=v
					break
			check(right!=null,"X corresponding wing")
			if right!=null:
				var l := u.rect.position.x-u.slot_x
				var r := right.rect.position.x-right.slot_x
				check(l<=0.001 and r>=-0.001,"X both wings spread")
				moved=moved or l<-0.1 or r>0.1
	check(moved,"X actual lateral motion")
	s.clear()

func _owner_and_motion_edges() -> void:
	for late in [true,false]:
		var s := _boss(16)
		var b := s.unit(s.boss_id)
		b.rect.position.y=s.profile.wall_top-b.stats.attack_range_px-b.size
		if late:
			s.hit(b.instance_id,b.hp*0.55,"physical",false)
		s._boss_attacks()
		var due := b.windup_end
		if late:
			while s.now_tick<=due:
				s.step()
			check(s.projectile_count()==1,"S16 body already fired")
		var before := s._next_projectile
		s.stop(b.instance_id,600)
		var follow_due: int = due+96 if late else due
		while s.now_tick<=follow_due:
			s.step()
		check(s._next_projectile==before+6 and b.stopped(s.now_tick),"S16 body stop preserves own guard volley")
		s.clear()
	var s := _boss(14)
	var b := s.unit(s.boss_id)
	b.rect.position.y=s.profile.wall_top-b.stats.attack_range_px-b.size
	s._boss_attacks()
	var guard_due := b.windup_end
	s.stop(b.instance_id,600)
	while s.now_tick<=guard_due:
		s.step()
	check(s.projectile_count()==2 and s._cycle==0,"S14 body stop does not cancel simultaneous guards")
	s.clear()
	s = _boss(11)
	b = s.unit(s.boss_id)
	s.hit(b.instance_id,b.hp*0.55,"physical",false)
	for i in 359:
		s.step()
	var g := s.unit(s._guards[0])
	g.rect.position.x-=64.0
	s.step()
	check(b.innate_barrier_hp==0,"S11 detached guard cannot grant return shield")
	for i in 360:
		s.step()
	check(is_equal_approx(b.innate_barrier_hp,b.stats.max_hp*0.05),"S11 subsequent true return")
	s.clear()
	s=_boss(5)
	b=s.unit(s.boss_id)
	s.hit(b.instance_id,b.hp*0.3,"physical",false)
	s.step()
	var add := s.unit(s.unit_ids()[-1])
	var x := add.rect.position.x
	s.knockback(add.instance_id,Vector2.RIGHT,32)
	s.step()
	check(add.rect.position.x>x,"summon receives horizontal knockback")
	s.clear()
	s=_boss(1)
	b=s.unit(s.boss_id)
	b.rect.position.y=s.profile.wall_top-b.stats.attack_range_px-b.size
	s.hit(b.instance_id,b.hp*0.55,"physical",false)
	s._boss_attacks()
	var due := b.windup_end
	while s.now_tick<=due:
		s.step()
	var origin: Vector2=s.snapshot().warnings[0].origin
	b.rect.position.y-=10
	check(s.snapshot().warnings[0].origin==origin,"S01 linked shot fixed warning origin")
	s.clear()
	s=_wave(15,"X")
	var wing: Runtime
	for id in s.unit_ids():
		var u:=s.unit(id)
		if wing==null and u.side==-1 and u.role_slot in ["a","b"]:
			wing=u
		else:
			s.hit(id,1e7,"fire",false)
	wing.rect.position.x=s.profile.field_width*0.5-wing.size
	s.knockback(wing.instance_id,Vector2.RIGHT,64)
	s.step()
	check(wing.rect.end.x<=s.profile.field_width*0.5,"X knockback cannot cross wing")
	s.clear()
	s=Sim.new()
	s.start(16,42,_sink)
	s._queue.clear()
	s._cursor=s._schedule.size()
	var healer:=_plain(s,27,Vector2(512,192))
	var target:=_plain(s,20,Vector2(544,192))
	healer.stats.interval_s=1.5
	healer.next_ability_tick=90
	target.hp=10
	s.now_tick=90
	s._support()
	s.now_tick=180
	s._support()
	check(is_equal_approx(target.hp,10+target.stats.max_hp*0.1),"edited healer interval is consumed")
	s.clear()
