extends SceneTree
## Verify every V3 recorder frame and exact source hash/boss boundary.
const Reader = preload("res://tests/ui/monster_guide_replay_reader.gd")
const Data = preload("res://scripts/world/campaign_v3_data.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("Guide replay: " + label)
	return value

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or not args[1].is_valid_int() or args[2]!="--candidate":
		quit(1)
		return
	var stage := int(args[1])
	var r:=Data.load_file(args[3],Data.SCHEMA_SOURCE,true)
	if not r.error.is_empty():
		push_error(r.error)
		quit(1)
		return
	var db:RefCounted=r.database
	var profile:Dictionary=db.stage(stage)
	var duration:=int(profile.normal_duration_s)*60
	var boss_profile:Dictionary=db.definition("boss_profiles",profile.boss_profile_id)
	var boss_id:=int(boss_profile.body.enemy_id)
	var bytes := FileAccess.get_file_as_bytes(args[0])
	var reader := Reader.new()
	if not _check(not profile.is_empty() and reader.open(bytes,stage,duration,db.source_hash), "open complete V3 recording"):
		quit(1)
		return
	_check(reader.reaches_boss(boss_id), "boss entry remains running at the expected tick")
	var previous_hits := 0
	var previous_exits := 0
	for i in range(reader.frame_count):
		var f := reader.frame(i)
		if not _check(not f.is_empty(),"decode frame %d" % i):
			break
		var e: Dictionary = f[0].enemy
		_check(str(e.phase) == ("boss" if i==reader.frame_count-1 else "normal") and not bool(e.ended), "phase %d" % i)
		_check(int(e.metrics.kills)==0 and int(e.metrics.boss_kills)==0, "no guide kills/rewards %d" % i)
		_check(int(f[1])>=previous_hits and int(f[3])>=previous_exits, "monotonic exit/damage %d" % i)
		if stage==1:
			_check(int(f[1])>=int(f[3]), "S01 recorded hits cover exits %d" % i)
		previous_hits = int(f[1])
		previous_exits = int(f[3])
	_check(previous_exits>0,"actual wall exits")
	var invalid := bytes.duplicate()
	invalid.encode_u32(0,0x4D475232)
	_check(not Reader.new().open(invalid,stage,duration,db.source_hash),"reject V2 format in V3")
	_check(not Reader.new().open(bytes,stage,duration),"reject V3 in V2 reader")
	_check(not Reader.new().open(bytes,stage,duration,"0".repeat(64)),"reject wrong source hash")
	print("V3_MONSTER_GUIDE_REPLAY_CHECKS %d failed=%d frames=%d exits=%d" % [checks,failures,reader.frame_count,previous_exits])
	if failures == 0:
		print("ARKANOID_V3_MONSTER_GUIDE_REPLAY_VERIFY_OK")
	quit(0 if failures==0 else 1)
