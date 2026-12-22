extends SceneTree
## Candidate-only actual application route; no normal save file read/written.
## Forced boundary checks are separate from the natural full balance matrix.
const Main=preload("res://scenes/main.tscn")
const App=preload("res://scripts/main.gd")
const BattleScreen=preload("res://scripts/ui/battle_screen.gd")
const SimV3=preload("res://scripts/world/campaign_v3_simulation.gd")
const Store=preload("res://scripts/persistence/json_store.gd")
const Schemas=preload("res://scripts/persistence/schemas.gd")
var checks:=0
var failures:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_PRODUCT_FAIL ",label)
func _hover(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)

func _hover_field(battle: BattleScreen, point: Vector2) -> void:
	var view_point := battle._battlefield.field_to_view(point)
	var local_point := battle._view_rect.position+view_point*battle._view_rect.size/Battlefield.VIEW_SIZE
	_hover(battle.get_global_transform_with_canvas()*local_point)

func run()->void:
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			output=arg.trim_prefix("--capture=")
	var base:="user://campaign_v3_product_"+Crypto.new().generate_random_bytes(12).hex_encode()
	check(DirAccess.make_dir_recursive_absolute(base)==OK,"isolated save dir")
	var progress:=Store.new(base.path_join("progress.json"),Schemas.progress)
	var settings:=Store.new(base.path_join("settings.json"),Schemas.settings)
	var app:=Main.instantiate() as App
	app.configure(progress,settings)
	root.add_child(app)
	app.set_physics_process(false)
	await process_frame
	check(app._initialized and app._campaign_v3_database!=null,"candidate loaded actual main")
	if app._initialized and app._campaign_v3_database!=null:
		check(app._go_menu() and app._new_game(false),"real menu/new campaign")
		check(app._combat!=null and app._combat.sim is SimV3,"actual V3 battle route")
		if app._combat!=null:
			var seed:=app._session.layout_seed()
			var world:=app._combat
			for i in range(90):
				app._physics_process(1.0/60.0)
			check(world.sim.now_tick==90 and world.sim.active_count()>0,"90 actual combat ticks")
			var battle := app._router.current as BattleScreen
			check(battle!=null,"actual V3 battle screen")
			if battle!=null:
				var first := Vector2(float(world.sim.profile.field_width)*0.35,float(world.sim.profile.wall_top)*0.4)
				var second := Vector2(float(world.sim.profile.field_width)*0.65,float(world.sim.profile.wall_top)*0.3)
				_hover_field(battle,first)
				check(world.player.aim.is_equal_approx(first),"mouse hover aims without click")
				_hover_field(battle,second)
				check(world.player.aim.is_equal_approx(second),"mouse hover follows next position")
				_hover(battle._group.get_global_rect().get_center())
				check(world.player.aim.is_equal_approx(second),"mouse over skill slots preserves aim")
			check(app.save_checkpoint()==Store.OK_STATUS,"persist isolated checkpoint")
			check(app._go_menu() and app._continue_game(),"real continue route")
			check(app._session.layout_seed()==seed and app._combat.sim is SimV3,"save restores candidate and seed")
			# Observe exact boss transition through production app physics.
			world=app._combat
			app._physics_process(1.0/60.0)
			world.sim.now_tick=int(world.sim.profile.boss_at_tick)-1
			app._physics_process(1.0/60.0)
			check(world.sim.boss_id>0 and world.sim.metrics.boss_reinforcements>0,"actual boss and adds")
			if not output.is_empty() and DisplayServer.get_name()!="headless":
				await process_frame
				await RenderingServer.frame_post_draw
				var img:=root.get_texture().get_image()
				check(img!=null and not img.is_empty() and img.save_png(output)==OK,"native render capture")
			var boss_id:=world.sim.boss_id
			check(world.sim.hit(boss_id,10000000.0,"physical",false),"fixture boss hit")
			for i in range(92):
				if app._combat==null:
					break
				app._physics_process(1.0/60.0)
			check(app._combat==null and app.current_screen_id()=="result" and app._last_stage_report.outcome=="boss_defeated","actual body winner and settlement")
			if app.current_screen_id()=="result":
				app._router.current._first_focus.emit_signal("pressed")
				check(app.current_screen_id()=="skill_tree" and app._next_stage==2,"actual next stage tree")
				app._router.current._first_focus.emit_signal("pressed")
				check(app._combat!=null and app._combat.stage==2 and app._combat.sim is SimV3,"next stage also candidate")
				if app._combat!=null:
					app._physics_process(1.0/60.0)
					check(app._combat.sim.now_tick==1,"next stage actual step")
	app.queue_free()
	await process_frame
	print("V3_PRODUCT checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_V3_PRODUCT_OK")
	quit(int(failures>0))
