extends RefCounted
## Editor/CLI-only integration: real MIT ProtonScatter modifier stack drives
## each deterministic authored cell. Runtime resource is addon-independent.
const RECIPE="res://assets/irish_surface/meadow_scatter_recipe.tres"
const REVISION="protonscatter@7198cc00078ebde61307578137c3f35223c6e438"

static func bake(world:MountainWorld,art:IrishMeadowArt,profile:String,area:Rect2)->MeadowScatterBake:
	var result:=MeadowScatterBake.new()
	result.profile=profile;result.bounds=area;result.catalog=art.baked_catalog
	result.terrain_signature=MeadowScatterBake.signature(world)
	result.clearance_signature=MeadowScatterBake.scene_clearance_signature(world)
	result.layout_backend=REVISION
	var stack:=load(RECIPE) as ProtonScatterModifierStack
	if stack==null or stack.stack.size()<2:push_error("ProtonScatter recipe unavailable");return result
	var authored:=stack.get_copy() as ProtonScatterModifierStack
	var n:=6 if profile=="web" else (38 if profile=="high" else 8)
	# Artist's recipe amount is expressed per Web cell; scale to requested
	# source density for desktop. The same pinned rotation/scale modifier
	# is retained from the editable resource.
	authored.stack[0].set("amount",roundi(float(authored.stack[0].get("amount"))*n*n/36.0))
	var generator:=ProtonScatter.new()
	generator.name="MeadowAuthorLayout"
	generator.force_rebuild_on_load=false
	generator.keep_static_colliders=false
	generator.enable_updates_in_game=false
	generator.dbg_disable_thread=true
	var shape:=ProtonScatterShape.new()
	var box:=ProtonScatterBoxShape.new();box.size=Vector3(MeadowScatterBake.CELL,1.0,MeadowScatterBake.CELL)
	shape.shape=box
	generator.add_child(shape)
	world.add_child(generator)
	generator.is_ready=false
	var grid:=MeadowScatterBake.exclusion_grid(world)
	var first:=Vector2i(floori(area.position.x/MeadowScatterBake.CELL),floori(area.position.y/MeadowScatterBake.CELL))
	var last:=Vector2i(ceili(area.end.x/MeadowScatterBake.CELL),ceili(area.end.y/MeadowScatterBake.CELL))
	for ix in range(first.x,last.x):
		for iz in range(first.y,last.y):
			var cell:=Vector2i(ix,iz)
			var mid:=Vector2(cell)*MeadowScatterBake.CELL+Vector2.ONE*MeadowScatterBake.CELL*.5
			shape.position=Vector3(mid.x,0,mid.y)
			generator.global_seed=MeadowScatterBake.RNG_SEED+ix*73856093+iz*19349663+(1 if profile=="web" else (2 if profile=="low" else 3))*83492791
			generator.domain.discover_shapes(generator)
			# Direct official modifier stack API, no render-node construction
			# during baking: its real point transform list becomes the resource.
			var transformed=await authored.start_update(generator,generator.domain)
			var records:=MeadowScatterBake.consume_layout_cell(world,cell,profile,art.baked_catalog,art.baked_small,art.baked_tall,grid,transformed.list)
			var cropped:=PackedFloat32Array()
			for i in range(0,records.size(),MeadowScatterBake.STRIDE):
				if area.has_point(Vector2(records[i+1],records[i+3])):
					for j in MeadowScatterBake.STRIDE:cropped.append(records[i+j])
			if cropped.size()>0:result.cells[cell]=cropped;result.count+=cropped.size()/MeadowScatterBake.STRIDE
	world.remove_child(generator);generator.queue_free()
	return result

# Actual official authored point templates for a 1.44 × .96 km region.
# Sixteen independently seeded layouts per density class; runtime applies
# cell-specific rotation/mirroring and exact physical-surface/habitat filtering.
static func bake_regional(world:MountainWorld,art:IrishMeadowArt,profile:String)->MeadowScatterBake:
	var result:=MeadowScatterBake.new()
	if not world.regional_profile is IrishRegionalTerrain:return result
	var terrain:=world.regional_profile as IrishRegionalTerrain
	result.profile=profile;result.bounds=Rect2(terrain.minimum,terrain.dimensions());result.catalog=art.baked_catalog
	result.terrain_signature=MeadowScatterBake.regional_signature(terrain)
	result.clearance_signature=MeadowScatterBake.scene_clearance_signature(world)
	result.layout_backend=REVISION+"/cell-templates"
	var standard:=IrishRegionalTerrain.new();standard.configure(0)
	var dense:=IrishRegionalTerrain.new();dense.configure(0);dense.enable_dense_geometry()
	result.regional_signatures=PackedStringArray([MeadowScatterBake.regional_signature(standard),MeadowScatterBake.regional_signature(dense)])
	var extent:=result.bounds.size
	result.regional_cell_count=ceili(result.bounds.end.x/MeadowScatterBake.CELL)-floori(result.bounds.position.x/MeadowScatterBake.CELL)
	result.regional_cell_count*=ceili(result.bounds.end.y/MeadowScatterBake.CELL)-floori(result.bounds.position.y/MeadowScatterBake.CELL)
	var stack:=load(RECIPE) as ProtonScatterModifierStack
	if stack==null or stack.stack.size()<2:push_error("ProtonScatter recipe unavailable");return result
	var generator:=ProtonScatter.new()
	generator.name="RegionalMeadowTemplateAuthor"
	generator.force_rebuild_on_load=false
	generator.keep_static_colliders=false
	generator.enable_updates_in_game=false
	generator.dbg_disable_thread=true
	var shape:=ProtonScatterShape.new()
	var box:=ProtonScatterBoxShape.new();box.size=Vector3(MeadowScatterBake.CELL,1.0,MeadowScatterBake.CELL)
	shape.shape=box
	shape.position=Vector3(MeadowScatterBake.CELL*.5,0,MeadowScatterBake.CELL*.5)
	generator.add_child(shape)
	world.add_child(generator);generator.is_ready=false
	generator.domain.discover_shapes(generator)
	for mode in (["normal","launch"] if profile=="high" else ["normal"]):
		var authored:=stack.get_copy() as ProtonScatterModifierStack
		var n:=6 if profile=="web" else (8 if profile=="low" else (38 if mode=="launch" else 20))
		authored.stack[0].set("amount",roundi(float(authored.stack[0].get("amount"))*n*n/36.0))
		var templates:Array=[]
		for index in 16:
			generator.global_seed=MeadowScatterBake.RNG_SEED+index*73856093+n*19349663
			var data=await authored.start_update(generator,generator.domain)
			var points:=PackedFloat32Array()
			for tr:Transform3D in data.list:
				points.append_array(PackedFloat32Array([tr.origin.x,tr.origin.z,tr.basis.get_euler().y,tr.basis.get_scale().x]))
			templates.append(points)
			result.count+=points.size()/4
		result.regional_templates[mode]=templates
	world.remove_child(generator);generator.queue_free()
	return result
