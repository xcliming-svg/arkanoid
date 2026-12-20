extends SceneTree
## Verify compiler budget independently against V2 primary shapes and the
## actual V3 runtime encounter resolver. No actual drop collection claim.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_ECONOMY_MANIFEST_FAIL ",label)

func run()->void:
	var a:=OS.get_cmdline_user_args()
	if a.size()!=4 or a[0]!="--candidate" or a[2]!="--legacy":
		quit(1)
		return
	var loaded:=Data.load_file(a[1],Data.SCHEMA_SOURCE,true)
	var legacy:Variant=JSON.parse_string(FileAccess.get_file_as_string(a[3]))
	check(loaded.error.is_empty() and legacy is Dictionary,"load both original sources")
	if not loaded.error.is_empty() or not legacy is Dictionary:
		quit(1)
		return
	var db:RefCounted=loaded.database
	var new_events:=0
	var old_events:=0
	var teaching_events:=0
	var split_count:=0
	for stage in range(1,17):
		var old:Dictionary=legacy.stages[stage-1]
		var split:Dictionary=legacy.rules.split
		var raw_old:=0
		for wave:Dictionary in old.waves:
			old_events+=1
			for slot:Array in legacy.shapes[str(int(old.season))][wave.layout]:
				var role:String=slot[2]
				if not wave.slots.has(role):
					continue
				var id:=str(int(wave.slots[role]))
				var coin:=0
				if wave.layout.begins_with("S") and role=="c":
					coin=int(split.coin)+int(split.child_count)*int(split.child_coin)
				elif wave.layout.begins_with("E") and role=="c":
					coin=int(old.elite[id].coin)
				else:
					coin=int(old.normal[id].coin)
				raw_old+=coin*(1 if float(slot[0])==0.0 else 2)
		var next:Dictionary=db.stage(stage)
		var raw_new:=0
		var parts:Dictionary={"normal":0,"elite":0,"miniboss":0,"split_parent":0,"split_child":0}
		for event:Dictionary in next.normal_events:
			new_events+=1
			var expansion:Dictionary=db.expand_encounter(stage,event.encounter_id,"normal")
			check(expansion.error.is_empty(),"resolve S%d %s"%[stage,event.id])
			if not expansion.error.is_empty():
				continue
			var introduced:=0
			var total:int=expansion.placements.size()
			for placement:Dictionary in expansion.placements:
				var u:Dictionary=placement.unit
				var reward:Dictionary=db.definition("reward_profiles",u.reward.profile_id)
				check(reward.coin_mode=="stage_scaled","normal stage_scaled reward S%d %s"%[stage,event.id])
				var coin:=int(u.reward.coin_base)
				raw_new+=coin
				var key:String=u.variant_id if u.variant_id in ["split_parent","split_child"] else ("miniboss" if u.role=="miniboss" else ("elite" if u.role=="elite" else "normal"))
				parts[key]+=coin
				if u.variant_id=="split_parent":
					split_count+=1
					var child:Dictionary=db.resolve_unit(stage,u.enemy_id,"split_child","normal")
					var children:=int(split.child_count)*int(child.reward.coin_base)
					parts.split_child+=children
					raw_new+=children
				if not event.learn_ids.is_empty() and u.enemy_id in event.learn_ids:
					introduced+=1
			if "learn" in event.tags:
				teaching_events+=1
				check(total==16 and introduced==2,"two new targets, 14 learned filler S%d %s"%[stage,event.id])
		check(raw_old>0 and raw_new>0,"nonzero raw S%d"%stage)
		var expected:=roundf(float(old.normal_coin_scale)*raw_old/float(raw_new)*10000.0)/10000.0
		check(is_equal_approx(float(next.normal_coin_scale),expected),"raw budget scale S%d"%stage)
		print("V3_ECONOMY_STAGE ",JSON.stringify({"stage":stage,"old_raw":raw_old,"new_raw":raw_new,"parts":parts,
			"old_scale":old.normal_coin_scale,"new_scale":next.normal_coin_scale,"expected_scale":expected,
			"old_scaled":float(old.normal_coin_scale)*raw_old,"new_scaled":float(next.normal_coin_scale)*raw_new}))
	check(old_events==506 and new_events==975 and split_count==12 and teaching_events==31,"all event and teaching totals")
	print("V3_ECONOMY_MANIFEST checks=",checks," failures=",failures," old=",old_events," new=",new_events," split=",split_count," teach=",teaching_events)
	if failures==0:
		print("ARKANOID_V3_ECONOMY_MANIFEST_OK")
	quit(int(failures>0))
