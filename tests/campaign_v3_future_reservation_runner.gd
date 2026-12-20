extends SceneTree
## Fixed-clock lookahead checks: optional events never reserve capacity;
## required repeated/alternative worst-case costs expire exactly at issue.
const Timeline=preload("res://scripts/world/campaign_v3_timeline.gd")
var checks:=0
var failures:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_FUTURE_RESERVATION_FAIL ",what)
func event(id:String,at:float,repeat_every:Variant,until:Variant,runs:Variant,required:bool)->Dictionary:
	return {"id":id,"clock":"normal_elapsed","at_s":at,"repeat_every_s":repeat_every,"until_s":until,"max_runs":runs,"encounter_id":"enc","priority":80 if required else 20,"ttl_s":5,"overflow":"required_report" if required else "wait_then_expire","tags":[],"learn_ids":[]}
func run()->void:
	var t:=Timeline.new()
	t.start([event("optional",5,null,null,1,false),event("learn",10,null,null,1,true),event("required_repeat",15,5,25,3,true)],1234,16,1,"normal")
	var costs:={"learn":16,"required_repeat":36}
	var src:={"id":0,"position":Vector2.ZERO,"hp":1.0,"max_hp":1.0}
	check(t.future_required_cells(0,599,costs)==0,"before first required")
	check(t.future_required_cells(0,600,costs)==16,"first learn boundary")
	check(t.future_required_cells(0,1200,costs)==88,"learn plus first two repeat occurrences")
	check(t.future_required_cells(0,1800,costs)==124,"until/max runs cap")
	check(t.issue(600,src,[],{}).size()==2,"optional and learn due")
	check(t.future_required_cells(600,900,costs)==108,"issued learn no longer reserved")
	check(t.issue(900,src,[],{}).size()==1,"first repeat issue")
	check(t.future_required_cells(900,600,costs)==72,"remaining two repeats")
	check(t.issue(1500,src,[],{}).size()==2,"two later repeats issued")
	check(t.future_required_cells(1500,600,costs)==0,"no duplicate future capacity")
	check(t.fault.is_empty(),"bounded scheduler no error")
	print("V3_FUTURE_RESERVATION checks=",checks," failures=",failures)
	if failures==0:print("ARKANOID_V3_FUTURE_RESERVATION_OK")
	quit(int(failures>0))
