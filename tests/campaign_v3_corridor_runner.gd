extends SceneTree
## Actual swept player ball traversal of opening corridors. Neutral test
## projectile is introduced at an open entrance, not a simulated player win.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
const Player=preload("res://scripts/world/player_ball_world.gd")
const Defs=preload("res://assets/ui/data/skill_definitions.gd")
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func sink(_amount:float)->bool:
	return true

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_CORRIDOR_FAIL ",label)

func first_internal_gap(sim:Sim,minimum:float)->Vector2:
	var intervals:Array[Vector2]=[]
	for id:int in sim.unit_ids():
		var r:Rect2=sim.unit(id).rect
		intervals.append(Vector2(r.position.y,r.end.y))
	intervals.sort()
	var end:=0.0
	var found:=Vector2(-1,0)
	var seen:=false
	for interval:Vector2 in intervals:
		if seen and interval.x-end>=minimum and interval.x-end>found.y:
			found=Vector2((end+interval.x)*.5,interval.x-end)
		end=maxf(end,interval.y)
		seen=true
	return found

func route(db:RefCounted,stage:int,diameter:float,kind:int)->Dictionary:
	var sim:=Sim.new()
	var result:={"kind":kind,"stage":stage,"diameter":diameter,"success":false,"width":0.0,"ticks":0,"fault":""}
	if not sim.set_database(db) or not sim.start(stage,1234,sink) or not sim.step():
		result.fault="opening setup "+sim.fault
		return result
	var radius:=diameter*.5
	var origin:=Vector2.ZERO
	var direction:=Vector2.ZERO
	if kind<2:
		var first:Dictionary=sim.arena.lanes["left" if kind==0 else "center"]
		var second:Dictionary=sim.arena.lanes["center" if kind==0 else "right"]
		var left:=float(first.x_cell+first.width_cells)*32.0
		var right:=float(second.x_cell)*32.0
		result.width=right-left
		origin=Vector2((left+right)*.5,float(sim.profile.wall_top)-radius-.01)
		direction=Vector2.UP
	else:
		var gap:=first_internal_gap(sim,diameter)
		result.width=gap.y
		if gap.x<0:
			result.fault="no opening horizontal gap fits diameter"
			sim.clear()
			return result
		origin=Vector2(radius+.01,gap.x)
		direction=Vector2.RIGHT
	var player:=Player.new()
	player.configure(sim)
	player._add(origin,direction*800.0,radius,0.0,8.0,0,"",{},0)
	var limit:=ceili((float(sim.profile.wall_top) if kind<2 else float(sim.profile.field_width))/800.0*60.0)+4
	for i in range(limit):
		if not sim.step([],[],player.tick,player.apply_frontstop):
			result.fault=sim.fault
			break
		result.ticks=i+1
		if player.balls.is_empty():
			break
		var b:Dictionary=player.balls[0]
		if kind<2 and b.position.y<=radius+14.0:
			result.success=true
			break
		if kind==2 and b.position.x>=float(sim.profile.field_width)-radius-14.0:
			result.success=true
			break
		# A reversal before the opposite boundary means actual collision.
		if Vector2(b.velocity).dot(direction)<=0.0:
			result.fault="actual trajectory reflected before passage"
			break
	result.geometry=sim.metrics.geometry_violations
	result.kills=sim.metrics.kills
	result.success=result.success and result.geometry==0 and result.kills==0
	player.clear()
	sim.clear()
	return result

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--candidate":
		quit(1)
		return
	var loaded:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(loaded.error.is_empty(),"candidate schema: "+str(loaded.error))
	if not loaded.error.is_empty():
		quit(1)
		return
	var size:Dictionary={}
	for definition:Dictionary in Defs.NODES:
		if definition.id=="size":
			size=definition
	check(not size.is_empty(),"existing size skill definition")
	if size.is_empty():
		quit(1)
		return
	var maximum:=Defs.value(size,int(size.max),int(size.extra))
	for stage in range(1,17):
		var diameter:=14.0 if stage<int(size.stage) else maximum
		for kind in range(3):
			var result:=route(loaded.database,stage,diameter,kind)
			print("V3_CORRIDOR ",JSON.stringify(result))
			check(result.success,"S%d actual ball passage route %d"%[stage,kind])
			check(float(result.width)>=maxf(64.0 if kind<2 else 32.0,diameter+8.0),"S%d width clearance route %d"%[stage,kind])
	print("V3_CORRIDOR checks=",checks," failures=",failures," maximum_size=",maximum)
	if failures==0:
		print("ARKANOID_V3_CORRIDOR_OK")
	quit(int(failures>0))
