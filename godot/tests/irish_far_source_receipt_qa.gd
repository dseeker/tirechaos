extends SceneTree
# Same source receipt works on original orphaned v4 and restored source.
# Whole-map 8m actual height digest plus seven predeclared outside-OPW anchors.
const PTS:=[Vector2(340.,-350.),Vector2(620.,350.),Vector2(940.,-350.),Vector2(940.,0.),Vector2(940.,350.),Vector2(1130.,0.),Vector2(1130.,350.)]
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_far_geomorphology")
	var exists:=false
	for row in p.get_property_list():
		if row.name=="far_geomorph_active":exists=true
	var active:bool=bool(p.get("far_geomorph_active")) if exists else false
	var count:=0
	var build_ms:=0.
	if exists:
		var f:Variant=p.get("far_geomorph_field")
		count=f.field.size()
		build_ms=f.build_ms
	var grid:=PackedFloat64Array()
	for x in range(-160,1281,8):
		for z in range(-480,481,8):grid.append(p.height(float(x),float(z)))
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(grid.to_byte_array())
	var anchors:Array=[]
	for q:Vector2 in PTS:anchors.append({"xz":[q.x,q.y],"physical_height":p.collision_height(q.x,q.y),"water":p.meadow_water_site_at(q.x,q.y)})
	print("FAR_SOURCE_RECEIPT ",JSON.stringify({"requested":requested,"actual_hook_exists":exists,"actual_active":active,"cache_posts":count,"build_ms":build_ms,"actual_grid_posts":grid.size(),"actual_grid_sha256":digest.finish().hex_encode(),"opw_active":p.opw_field_relief_active,"lower_active":p.lower_brook_active,"anchors":anchors}))
	quit(0)
