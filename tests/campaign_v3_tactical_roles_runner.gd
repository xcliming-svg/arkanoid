extends SceneTree
## Small functional checks using actual generated encounter definitions and
## actual swept movement/hits. Isolated encounter fixture, not a time or
## balance measurement. No production or example JSON changes.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func sink(_amount:float)->bool:return true
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_TACTICAL_ROLES_FAIL ",label)
func event_for(db:RefCounted,tag:String,min_squads:int)->Dictionary:
	for stage:Dictionary in db.root().stages:
		for event:Dictionary in stage.normal_events:
			var enc:Dictionary=db.definition("encounters",event.encounter_id)
			if tag in enc.tactical_tags and not "teach" in enc.tactical_tags and not "opening" in enc.tactical_tags and enc.squad_instances.size()>=min_squads:
				return {"stage":stage.id,"event":event,"enc":enc}
	return {}
func fixture(db:RefCounted,found:Dictionary)->RefCounted:
	if found.is_empty():
		check(false,"encounter missing")
		return null
	var sim:=Sim.new()
	if not sim.set_database(db) or not sim.start(int(found.stage),1234,sink):
		check(false,"isolated world setup")
		return null
	sim.timeline.clear()
	sim._queue.clear()
	sim._queue_encounter({"encounter_id":found.event.encounter_id,"event_id":"fixture","occurrence":1,"due_tick":0,"expiry_tick":0,"priority":100,"overflow":"required_report","learn_ids":[]}, "normal")
	check(sim.step() and sim.active_count()>0,"actual admission "+str(found.enc.tactical_tags))
	return sim
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--candidate":
		quit(1)
		return
	var loaded:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(loaded.error.is_empty(),"candidate validation "+loaded.error)
	if not loaded.error.is_empty():
		quit(1)
		return
	var db:RefCounted=loaded.database
	var found:=event_for(db,"F04",2)
	var sim:RefCounted=fixture(db,found)
	if sim!=null:
		var origins:Dictionary={}
		for id:int in sim.unit_ids():
			var u=sim._vunit(id)
			if u.movement_id=="p2":origins[id]=u.center()
		for tick:int in range(120):
			if not sim.step():break
		var left:=0.0
		var right:=0.0
		var forward:=0.0
		for id:int in origins:
			if not sim._units.has(id):continue
			var u=sim._vunit(id)
			var delta:Vector2=u.center()-origins[id]
			if u.side<0:left=maxf(left,-delta.x)
			else:right=maxf(right,delta.x)
			forward=maxf(forward,delta.y)
		check(left>1 and right>1 and forward>1,"F04 both wings and forward drift")
		check(sim.fault.is_empty() and sim.metrics.geometry_violations==0,"F04 geometry")
		print("V3_F04 left=",left," right=",right," forward=",forward)
		sim.clear()
	found=event_for(db,"F05",1)
	sim=fixture(db,found)
	if sim!=null:
		var selected:Dictionary={}
		for key:String in sim._squads:
			var g:Dictionary=sim._squads[key]
			if g.definition.has("reform_rule") and g.front.size()>=3:
				selected=g
				break
		check(not selected.is_empty(),"F05 configured front/rear reform")
		if not selected.is_empty():
			var front:Array=selected.front.duplicate()
			var rear:int=0
			for id:int in selected.members:
				if sim._vunit(id).formation_role=="light":
					rear=id
					break
			check(rear>0 and is_equal_approx(float(sim._vunit(rear).squad_mult),.95),"F05 role speed .95V")
			for i:int in range(ceili(front.size()/2.0)):
				sim.hit(front[i],100000.0,"physical",false)
			check(sim.step(),"F05 actual hit-driven reform tick")
			check(selected.reformed and not selected.broken,"F05 partial front loss reforms without full break")
			var u=sim._vunit(rear)
			check(u!=null and is_equal_approx(float(u.squad_mult),1.05) and int(u.reform_until)>sim.now_tick,"F05 only rear 1.05V after hold")
			for tick:int in range(60):
				if not sim.step():break
			check(sim.metrics.geometry_violations==0 and sim.fault.is_empty(),"F05 no overlap after reform")
		sim.clear()
	found=event_for(db,"F10",3)
	sim=fixture(db,found)
	if sim!=null:
		var tags:Dictionary={}
		var paths:Dictionary={}
		for instance:Dictionary in found.enc.squad_instances:
			tags[instance.tactical_tag]=true
			paths[db.definition("squads",instance.squad_id).movement_id]=true
		check(tags.size()==2 and paths.size()>=2,"F10 exactly two independently declared templates")
		for tick:int in range(240):
			if not sim.step():break
		check(sim.fault.is_empty() and sim.metrics.geometry_violations==0,"F10 actual combined movement")
		sim.clear()
	var mb:Dictionary={}
	for stage:Dictionary in db.root().stages:
		for event:Dictionary in stage.normal_events:
			if not "mb" in event.tags:continue
			var enc:Dictionary=db.definition("encounters",event.encounter_id)
			var kind:String=enc.tactical_tags[1]
			if mb.has(kind):continue
			mb[kind]=true
			var exp:Dictionary=db.expand_encounter(stage.id,event.encounter_id,"normal")
			var leaders:=0
			var support_path:=""
			for p:Dictionary in exp.placements:
				if p.unit.role=="miniboss":
					leaders+=1
					support_path=p.movement_id
			check(leaders==1 and support_path=={"a":"p0","b":"p0","c":"p5","d":"p4"}[kind],"MB "+kind+" independently assigned leader movement")
	check(mb.size()==4,"all four MB variants")
	print("V3_TACTICAL_ROLES checks=",checks," failures=",failures)
	if failures==0:print("ARKANOID_V3_TACTICAL_ROLES_OK")
	quit(int(failures>0))
