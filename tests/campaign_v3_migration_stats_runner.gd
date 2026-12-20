extends SceneTree
## Independent numeric migration audit: expected values from the preserved V2
## source, not from the converter's own diff. Special behavior sequencing is
## outside this numeric audit and must be tested separately.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Schema=preload("res://scripts/world/campaign_v3_schema.gd")
var checks:=0
var failures:=0
var records:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("MIGRATION_STAT_FAIL ",label)

func value(actual:Variant,want:Variant,label:String)->void:
	if typeof(actual) in [TYPE_FLOAT,TYPE_INT] and typeof(want) in [TYPE_FLOAT,TYPE_INT]:
		check(is_equal_approx(float(actual),float(want)),label+" actual="+str(actual)+" expected="+str(want))
	else:
		check(actual==want,label+" actual="+str(actual)+" expected="+str(want))

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=4 or args[0]!="--legacy" or args[2]!="--migrated":
		printerr("Expected --legacy PATH --migrated PATH")
		quit(1)
		return
	var old:=Schema.parse(FileAccess.get_file_as_bytes(args[1]))
	var result:=Data.load_file(args[3],Data.SCHEMA_SOURCE,true)
	if not old.error.is_empty() or not result.error.is_empty():
		printerr("Migration inputs invalid ",old.error," ",result.error)
		quit(1)
		return
	var db:RefCounted=result.database
	var guards:Dictionary={}
	var adds:Dictionary={}
	var splits:Dictionary={}
	for stage:Dictionary in old.data.stages:
		if stage.boss.params.has("guard_id"):guards[str(int(stage.boss.params.guard_id))]=true
		if stage.boss.params.has("add_id"):adds[str(int(stage.boss.params.add_id))]=true
		for wave:Dictionary in stage.waves:
			if str(wave.layout).begins_with("S"):splits[str(int(wave.slots.c))]=true
	var rule:Dictionary=old.data.rules.split
	for stage:Dictionary in old.data.stages:
		var n:=int(stage.stage)
		var count:=records
		for id:String in stage.normal:
			if id in ["37","49"]:continue
			var source:Dictionary=stage.normal[id]
			audit(db,n,id,"normal",source,old.data.catalog[id])
			if guards.has(id):audit(db,n,id,"boss_guard",source,old.data.catalog[id])
			if adds.has(id):audit(db,n,id,"boss_add",source,old.data.catalog[id])
			if n>=5 and splits.has(id):
				var parent:=source.duplicate(true)
				parent.merge({"hp":stage.ref_attack*rule.hp_in_ref_hits,"size_px":rule.size_px,"barrier_hp":rule.barrier_hp,"coin":rule.coin},true)
				var child:=source.duplicate(true)
				child.merge({"hp":stage.ref_attack*rule.child_hits,"size_px":rule.child_px,"barrier_hp":0,"coin":rule.child_coin,"speed_px_s":source.speed_px_s*1.15,"damage":source.damage*rule.child_damage_ratio},true)
				audit(db,n,id,"split_parent",parent,old.data.catalog[id])
				audit(db,n,id,"split_child",child,old.data.catalog[id])
		for id:String in stage.elite:
			audit(db,n,id,"elite",stage.elite[id],old.data.catalog[id])
		var boss_id:=str(int(stage.boss.id))
		audit(db,n,boss_id,"boss",stage.boss,old.data.catalog[boss_id])
		value(records-count,db.stage(n).stat_overrides.size(),"S%d override coverage"%n)
	print("V3_MIGRATION_STATS records=",records," checks=",checks," failures=",failures)
	if failures==0:print("ARKANOID_V3_MIGRATION_STATS_OK")
	quit(int(failures>0))

func audit(db:RefCounted,n:int,id:String,variant:String,source:Dictionary,catalog:Dictionary)->void:
	records+=1
	var tag:="S%d/%s/%s "%[n,id,variant]
	var boss_phase:=variant in ["boss","boss_guard","boss_add"]
	var row:Dictionary=db.resolve_unit(n,id,variant,"boss" if boss_phase else "normal")
	check(not row.is_empty(),tag+"resolved")
	if row.is_empty():return
	value(row.stats.hp,source.hp,tag+"hp")
	value(row.stats.size_px,source.get("size_px",32),tag+"size")
	value(row.stats.move_speed_px_s,source.speed_px_s,tag+"speed")
	var barrier_hp:float=source.get("barrier_hp",0)
	var innate:=variant in ["normal","boss_guard","boss_add"]
	var barrier_kind:String=catalog.barrier if innate and barrier_hp>0 else "none"
	var resists:Dictionary={}
	if innate and catalog.resist!="none":resists[catalog.resist]=catalog.resist_pct
	if variant=="boss" and n==7:
		barrier_hp=source.hp*source.params.shield_pct/100.0
		barrier_kind="all"
	value(row.stats.barrier.hp,barrier_hp,tag+"barrier hp")
	value(row.stats.barrier.kind,barrier_kind,tag+"barrier kind")
	value(row.stats.resist_pct,resists,tag+"resistance")
	value(row.reward.coin_base,0 if variant in ["boss_guard","boss_add"] else source.coin,tag+"coin")
	var kind:="projectile" if variant=="boss" or source.get("mode")=="원거리" else "melee"
	if source.get("mode")=="지원" and variant!="boss":
		value(row.attack_ids.size(),0,tag+"support no attack")
		return
	value(row.attack_ids.size(),1,tag+"base attack count")
	if row.attack_ids.is_empty():return
	var attack:Dictionary=row.attack_records[row.attack_ids[0]]
	value(attack.kind,kind,tag+"attack kind")
	value(attack.damage.amount,source.damage,tag+"base attack damage")
	value(attack.period_s,source.period_s,tag+"period")
	value(attack.windup_s,source.windup_s,tag+"windup")
	value(attack.range_px,source.attack_range_px,tag+"range")
	if kind=="projectile":
		var shot:Dictionary=db.definition("projectiles",attack.projectile_id)
		value(shot.speed_px_s,source.projectile_speed_px_s,tag+"projectile speed")
		value(shot.radius_px,source.get("projectile_radius_px",5),tag+"projectile radius")
		value(attack.angles_deg,source.get("angles_deg",[0]),tag+"angles")
