extends SceneTree
## Verify the actual recorder output, including all chunks and the V2 boss boundary.
const Reader = preload("res://tests/ui/monster_guide_replay_reader.gd")
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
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
	if args.size() != 2 or not args[1].is_valid_int():
		quit(1)
		return
	var stage := int(args[1])
	var profile := Profile.get_stage(stage)
	var bytes := FileAccess.get_file_as_bytes(args[0])
	var reader := Reader.new()
	if not _check(not profile.is_empty() and reader.open(bytes,stage,int(profile.boss_at_tick)), "open complete V2 recording"):
		quit(1)
		return
	_check(reader.reaches_boss(int(profile.boss.id)), "boss entry remains running at the expected tick")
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
			_check(int(f[1])==int(f[3]), "S01 one melee hit per exit %d" % i)
		previous_hits = int(f[1])
		previous_exits = int(f[3])
	_check(previous_exits>0,"actual wall exits")
	var invalid := bytes.duplicate()
	invalid.encode_u32(0,0x4D475231)
	_check(not Reader.new().open(invalid,stage,int(profile.boss_at_tick)),"reject prior V1 replay format")
	print("MONSTER_GUIDE_REPLAY_CHECKS %d failed=%d frames=%d exits=%d" % [checks,failures,reader.frame_count,previous_exits])
	if failures == 0:
		print("ARKANOID_MONSTER_GUIDE_REPLAY_VERIFY_OK")
	quit(0 if failures==0 else 1)
