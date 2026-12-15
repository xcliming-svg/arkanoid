extends RefCounted
## QA only. Read counters and instance IDs; do not retain nodes or textures.
## Godot's public API does not enumerate internal WorkerThreadPool groups.

static func mode() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("window.__arkanoidExitTraceMode || 'web'",true))
	return "native"

static func _walk(node: Node, stats: Dictionary) -> void:
	stats.tree_nodes += 1
	if node is SubViewport:
		var viewport := node as SubViewport
		stats.viewports.append({
			"id":str(viewport.get_instance_id()),"path":str(viewport.get_path()) if viewport.is_inside_tree() else "<detached>",
			"size":[viewport.size.x,viewport.size.y],
			"update_mode":int(viewport.render_target_update_mode),
			"children":viewport.get_child_count(true),
			"queued":viewport.is_queued_for_deletion()
		})
	if node is WorldShadowLayer:
		var layer := node as WorldShadowLayer
		stats.shadows.append({
			"id":str(layer.get_instance_id()),"path":str(layer.get_path()) if layer.is_inside_tree() else "<detached>",
			"mask_id":str(layer._mask.get_instance_id()) if is_instance_valid(layer._mask) else "<freed>",
			"casters":layer._casters.size(),"bands":layer._feet.bands.size() if is_instance_valid(layer._feet) else 0,
			"updates":layer.update_count,"texture_bound":layer.texture != null,
			"material_bound":layer.material != null,"queued":layer.is_queued_for_deletion()
		})
	for child in node.get_children(true):
		_walk(child,stats)

static func mark(tree: SceneTree, phase: String, detail: Dictionary = {}, trace_mode: String = "") -> void:
	var stats: Dictionary = {"tree_nodes":0,"viewports":[],"shadows":[]}
	if tree != null and is_instance_valid(tree.root):
		_walk(tree.root,stats)
	var entry := {
		"phase":phase,"mode":mode() if trace_mode.is_empty() else trace_mode,"ticks_ms":Time.get_ticks_msec(),
		"process_frame":Engine.get_process_frames(),"physics_frame":Engine.get_physics_frames(),
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphan_nodes":int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"video_bytes":int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"texture_bytes":int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"tree":stats,"detail":detail
	}
	print("ENV_EXIT_TRACE ",JSON.stringify(entry))

static func ids_alive(ids: Array[int]) -> Dictionary:
	var live := {}
	for id in ids:
		live[str(id)] = is_instance_id_valid(id)
	return live

static func subtree_ids(root: Node) -> Array[int]:
	var result: Array[int] = []
	if not is_instance_valid(root):
		return result
	# Track only the root and render-related nodes, not thousands of sprites.
	if root is SubViewport or root is WorldShadowLayer or root is Battlefield:
		result.append(root.get_instance_id())
	for child in root.get_children(true):
		result.append_array(subtree_ids(child))
	return result

# Only scene-owned render resources. Shared imported sprites and fonts are
# deliberately excluded: ResourceLoader cache residency is not a leak.
static func _track_resource(resource: Object, role: String, result: Dictionary) -> void:
	if is_instance_valid(resource):
		var id := str(resource.get_instance_id())
		if not result.has(id):
			result[id] = {"role":role,"type":resource.get_class()}

static func _resource_walk(node: Node, result: Dictionary) -> void:
	if node is SubViewport:
		_track_resource((node as SubViewport).world_2d,"viewport.world_2d",result)
	if node is TextureRect:
		var texture := (node as TextureRect).texture
		if texture is ViewportTexture:
			_track_resource(texture,"display.viewport_texture",result)
	if node is WorldShadowLayer:
		var shadow := node as WorldShadowLayer
		_track_resource(shadow.texture,"shadow.viewport_texture",result)
		_track_resource(shadow.material,"shadow.shader_material",result)
	if node is BattlefieldEnvironment:
		var environment := node as BattlefieldEnvironment
		for key in environment._ground_cache:
			_track_resource(environment._ground_cache[key].texture,"ground."+str(key),result)
		_track_resource(environment._foot_image,"monsters.foot_image",result)
	if node is BattlefieldCastle:
		var castle := node as BattlefieldCastle
		for key in castle._cache:
			_track_resource(castle._cache[key],"castle."+str(key),result)
		for key in castle._parts:
			_track_resource(castle._parts[key],"castle.part."+str(key),result)
	for child in node.get_children(true):
		_resource_walk(child,result)

static func resource_ids(root: Node) -> Dictionary:
	var result := {}
	if is_instance_valid(root):
		_resource_walk(root,result)
	return result

static func resources_alive(tracked: Dictionary) -> Dictionary:
	var result := {}
	for id in tracked:
		var item: Dictionary = tracked[id].duplicate()
		item.alive = is_instance_id_valid(int(id))
		result[id] = item
	return result
