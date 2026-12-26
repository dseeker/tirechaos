extends SceneTree
# Real upstream modifier transforms stored as native, reusable cell templates.
func _initialize()->void:call_deferred("run")
func run()->void:
	var plan:=CalderaBiomePlan.new()
	var scene:=Node3D.new();root.add_child(scene)
	var part:=ProtonScatter.new()
	part.name="CalderaBiomeAuthor";part.force_rebuild_on_load=false
	part.keep_static_colliders=false;part.enable_updates_in_game=false;part.dbg_disable_thread=true
	var shape:=ProtonScatterShape.new()
	var box:=ProtonScatterBoxShape.new();box.size=Vector3(CalderaBiomePlan.CELL,1.0,CalderaBiomePlan.CELL)
	shape.shape=box
	shape.position=Vector3(CalderaBiomePlan.CELL*.5,0,CalderaBiomePlan.CELL*.5)
	part.add_child(shape);scene.add_child(part);part.is_ready=false
	part.domain.discover_shapes(part)
	var recipe:=load("res://assets/caldera_biome/caldera_scatter_recipe.tres") as ProtonScatterModifierStack
	for kind in ["web","low","high"]:
		plan=CalderaBiomePlan.new();plan.profile=kind
		plan.backend="protonscatter@7198cc00078ebde61307578137c3f35223c6e438/caldera-cell-templates"
		var stack:=recipe.get_copy() as ProtonScatterModifierStack
		var amount:=32 if kind=="web" else (56 if kind=="low" else 140)
		stack.stack[0].set("amount",amount)
		for index in 16:
			part.global_seed=713649+index*73856093+amount*19349663
			var data=await stack.start_update(part,part.domain)
			var points:=PackedFloat32Array()
			for tr:Transform3D in data.list:
				points.append_array(PackedFloat32Array([tr.origin.x,tr.origin.z,tr.basis.get_euler().y,tr.basis.get_scale().x]))
			plan.templates.append(points);plan.count+=points.size()/4
		var err:=ResourceSaver.save(plan,"res://assets/caldera_biome/caldera_bake_"+kind+".res",ResourceSaver.FLAG_COMPRESS)
		print("CALDERA BIOME BAKE ",kind," ",plan.count," result=",err)
		if err!=OK:quit(1);return
	scene.queue_free();quit(0)
