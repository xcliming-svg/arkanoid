extends SceneTree
## Real identical high-density attack/effect/ball workload with the stable
## potential-program index enabled versus the scan reference. No skipped ticks.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
const Player=preload("res://scripts/world/player_ball_world.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func sink(_amount:float)->bool:return true
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_PROGRAM_INDEX_FAIL ",label)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--stress":
		quit(1)
		return
	var x:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(x.error.is_empty(),"fixture schema")
	if not x.error.is_empty():
		quit(1)
		return
	var a:=Sim.new()
	var b:=Sim.new()
	b.enable_program_index=false
	check(a.set_database(x.database) and b.set_database(x.database) and a.start(16,42,sink) and b.start(16,42,sink),"same start")
	check(a.step() and b.step(),"initial actual 1225")
	var pa:=Player.new()
	var pb:=Player.new()
	pa.configure(a);pb.configure(b)
	pa.set_aim(Vector2(1024,32));pb.set_aim(Vector2(1024,32))
	var actual:=0
	var peak_programs:=a._program_units.size()
	for tick in range(300):
		if tick%30==0:
			var request:={"id":"","kind":"ball","count":8,"diameter":14.0,"speed":800.0,"lifetime":3.0,"damage":0.01,"pierce":0,"source":"main","effect":{}}
			check(pa.accept(request) and pb.accept(request),"same actual launcher")
		if tick==100:
			var id:int=a._program_units[0].instance_id
			a.stop(id,30);b.stop(id,30)
		if not a.step([],[],pa.tick,pa.apply_frontstop) or not b.step([],[],pb.tick,pb.apply_frontstop):
			check(false,"actual tick "+str(tick)+" "+a.fault+" "+b.fault)
			break
		actual+=1
		var eq:=a.unit_ids()==b.unit_ids() and a.metrics==b.metrics and a._projectiles==b._projectiles and pa.balls==pb.balls and a._pending_trace==b._pending_trace
		if eq:
			for id:int in a.unit_ids():
				var u:=a._vunit(id)
				var v:=b._vunit(id)
				if u.rect!=v.rect or u.hp!=v.hp or u.motion!=v.motion or u.effects.active_ids()!=v.effects.active_ids() or u.modifiers!=v.modifiers or u.program._hit_count!=v.program._hit_count or u.program._attack_count!=v.program._attack_count or u.stop_expiry!=v.stop_expiry:
					eq=false
					printerr("V3_PROGRAM_INDEX_FIRST_DIFF tick=",tick," id=",id)
					break
		check(eq,"all units, effects, attacks, balls, metrics T"+str(tick))
		if not eq:break
	check(actual==300 and a.metrics.alive_cells==1225 and a.metrics.geometry_violations==0,"same real workload")
	check(peak_programs>0 and peak_programs<1225 and a.metrics.events>0,"index subset and real actions")
	print("V3_PROGRAM_INDEX checks=",checks," failures=",failures," ticks=",actual," program_units=",peak_programs," events=",a.metrics.events)
	pa.clear();pb.clear();a.clear();b.clear()
	if failures==0:print("ARKANOID_V3_PROGRAM_INDEX_OK")
	quit(int(failures>0))
