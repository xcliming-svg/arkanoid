extends SceneTree
## Record the original production simulation, never a parallel approximation.
const Combat = preload("res://scripts/world/combat_world.gd")
const STRIDE := 4
const CHUNK_FRAMES := 30
const MAGIC := 0x4D475231
var hits := 0
var damage := 0.0

func _initialize() -> void:
	call_deferred("_run")

func _sink(amount: float) -> bool:
	hits += 1
	damage += amount
	return true

func _capture(world: Combat) -> Array:
	# Keep the complete production snapshot, including new renderer fields.
	return [world.snapshot(), hits, damage, world.sim.wall_exits]

func _flush(file: FileAccess, frames: Array) -> bool:
	var raw := var_to_bytes(frames)
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	if packed.is_empty() or raw.size() > 64 * 1024 * 1024:
		return false
	file.store_32(packed.size())
	file.store_32(raw.size())
	file.store_buffer(packed)
	frames.clear()
	return file.get_error() == OK

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or not args[1].is_valid_int() or not args[2].is_valid_int() or int(args[2]) <= 0:
		push_error("Expected output file, stage and time budget in seconds")
		quit(1)
		return
	var stage := int(args[1])
	var budget_us := int(args[2]) * 1000000
	var world := Combat.new()
	if not world.start(stage, 0, _sink):
		push_error("Replay start failed")
		quit(1)
		return
	world.sim.exit_after_wall_attack = true
	var duration: int = int(world.sim.profile.duration_ticks)
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null or duration % STRIDE != 0:
		push_error("Replay file or duration invalid")
		quit(1)
		return
	file.store_32(MAGIC)
	file.store_32(stage)
	file.store_32(STRIDE)
	file.store_32(CHUNK_FRAMES)
	file.store_32(duration)
	var frames: Array = [_capture(world)]
	var count := 1
	var start_us := Time.get_ticks_usec()
	while not world.sim.ended:
		if not world.step(0.0):
			push_error("Replay simulation failed: " + world.sim.fault)
			quit(1)
			return
		if world.sim.now_tick % STRIDE == 0:
			frames.append(_capture(world))
			count += 1
			if frames.size() == CHUNK_FRAMES and not _flush(file, frames):
				push_error("Replay chunk failed")
				quit(1)
				return
			if Time.get_ticks_usec() - start_us >= budget_us and not world.sim.ended:
				break
	if not frames.is_empty() and not _flush(file, frames):
		push_error("Replay final chunk failed")
		quit(1)
		return
	var length := file.get_position()
	var recorded_ticks: int = world.sim.now_tick
	# Header carries the actual playable duration, not the planned duration.
	file.seek(16)
	file.store_32(recorded_ticks)
	file.close()
	if recorded_ticks <= 0 or recorded_ticks > duration or count != recorded_ticks / STRIDE + 1 or (world.sim.ended and world.sim.outcome != "survived"):
		push_error("Replay recording invalid")
		quit(1)
		return
	print("ARKANOID_MONSTER_REPLAY_OK stage=%d frames=%d bytes=%d exits=%d seconds=%.2f recorded=%d/%d ticks" % [stage,count,length,world.sim.wall_exits,float(Time.get_ticks_usec()-start_us)/1000000.0,recorded_ticks,duration])
	world.clear()
	quit(0)
