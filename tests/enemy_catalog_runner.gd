extends SceneTree
## V2 §§5–7. Validate every record through the production variant path.
const Catalog = preload("res://scripts/world/enemy_catalog.gd")
const Stats = preload("res://scripts/world/enemy_variant.gd")
const Data = preload("res://scripts/world/campaign_data.gd")
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("CATALOG_FAIL ",label)

func _initialize() -> void:
	var entries := Catalog.load_catalog()
	check(entries.size()==49 and Catalog.get_definition(0)==null and Catalog.get_definition(50)==null,"49 IDs")
	var sheet := load("res://local/legion/spritesheet.png") as Texture2D
	check(sheet!=null and sheet.get_size()==Vector2(224,224),"original 7x7 atlas")
	for id in range(1,50):
		var d := Catalog.get_definition(id)
		var rect := Rect2i(((id-1)%7)*32,floori((id-1)/7.0)*32,32,32)
		check(d.is_valid() and d.atlas_rect()==rect and d!=entries[id],"atlas %d"%id)
		var resistance := "none"
		if id in [12,14,15,20,28,30,31,32,34,37,45,48]:
			resistance="physical"
		if id in [18,23,38,43,44,49]:
			resistance="fire"
		if id in [19,21,22,36,47]:
			resistance="ice"
		check(d.resist_element==resistance and d.resist_ratio==(0.0 if resistance=="none" else 0.3),"resist %d"%id)
		check(d.barrier==("front" if id in [14,20,30,45] else ("all" if id in [21,22,32,36] else "none")),"barrier %d"%id)
	for n in range(1,17):
		var s := Data.stage(n)
		for key in s.normal:
			var r: Dictionary = s.normal[key]
			var v := Stats.calculate(int(key),n,1)
			if int(key) in [37,49]:
				check(v.is_empty(),"boss only")
				continue
			check(v.max_hp==r.hp and v.innate_barrier_hp==r.barrier_hp and v.individual_speed==r.speed_px_s and v.damage==r.damage and v.coin==r.coin and v.period_s==r.period_s,"normal %d/%s"%[n,key])
			v.hp = 0
			check(r.hp>0,"instance isolation")
		for key in s.elite:
			var e := Stats.calculate(int(key),n,1,"E",64)
			check(e.max_hp==s.elite[key].hp and e.slow_mult==0.8 and e.knock_mult==0.75 and e.stop_mult==0.8,"E "+key)
		var b := Stats.calculate(s.boss.id,n,1,"B",s.boss.size_px)
		check(b.max_hp==s.boss.hp and b.coin==s.boss.coin and b.slow_mult==0.5 and b.knock_mult==0.35 and b.stop_mult==0.5,"boss %d"%n)
		check(Stats.calculate(s.boss.id,n,1,"B",32).is_empty(),"reject bad boss")
	check(Stats.calculate(1,1,1,"E",64).is_empty() and Stats.calculate(1,5,1,"S",64).is_empty(),"illegal variants")
	print("CATALOG checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_ENEMY_CATALOG_OK")
	quit(int(failures>0))
