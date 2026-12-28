extends "res://tests/swiss_full_resort_catalog_support_diagnostic_qa.gd"
## Test only: compare existing 1mm upper bound with engine's stock shape
## property, effective convex radius remains Jolt's shortest-axis fraction.
## No geometry/mass/pose/scene/project engine settings or contact report changes.
func run_case(world:SwissTerrain,landmarks:Node,spec:Dictionary,rec:Dictionary)->void:
	var src:=Catalog.source(rec.recipe);var originals:Array[float]=[];var before:Array[String]=[];var after:Array[String]=[];var margins:Array[float]=[]
	var use_stock:bool="--swiss-test-stock-radius" in OS.get_cmdline_user_args()
	for part in src.parts:
		var shape:Shape3D=part.shape;originals.append(shape.margin)
		var geom:=str(shape_points(shape))+str(part.shape_transform)
		before.append(geom)
		if use_stock:
			var stock:Shape3D=BoxShape3D.new() if shape is BoxShape3D else ConvexPolygonShape3D.new()
			shape.margin=stock.margin
		margins.append(shape.margin)
		after.append(str(shape_points(shape))+str(part.shape_transform))
	check(before==after and originals.all(func(v):return absf(v-.001)<.000001),rec.recipe+" identical shape points/transforms; original source 1mm cap")
	print("SWISS CONVEX RADIUS CASE ",JSON.stringify({"recipe":rec.recipe,"id":spec.id,"stock_upper_bound":use_stock,"old":originals,"active":margins,"geometry_sha":JSON.stringify(before).sha256_text(),"mass":src.mass,"com":vec(src.com),"jolt_fraction":ProjectSettings.get_setting("physics/jolt_physics_3d/collisions/collision_margin_fraction",null)}))
	await super.run_case(world,landmarks,spec,rec)
	for i in src.parts.size():src.parts[i].shape.margin=originals[i]
