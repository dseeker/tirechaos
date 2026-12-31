extends SceneTree
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func expected(v:PackedFloat32Array,p:Vector2)->float:
	var uv:=((p+Vector2(4,4))/8.0).clamp(Vector2.ZERO,Vector2.ONE)*4.0
	var cell:=Vector2i(uv.floor());var j:=(cell+Vector2i.ONE).min(Vector2i(4,4));var f:=uv-Vector2(cell)
	var a:=v[cell.y*5+cell.x];var b:=v[cell.y*5+j.x];var c:=v[j.y*5+cell.x];var d:=v[j.y*5+j.x]
	return 6.0*(a+(b-a)*f.x+(c-a)*f.y if f.x+f.y<=1.0 else d+(c-d)*(1.0-f.x)+(b-d)*(1.0-f.y))
func tile_prefix(grass:OpenGrass3D)->Dictionary:
	var out:Dictionary={}
	for tile in grass._tiles:
		var p:Vector3=tile.global_position;var positions:Array=[]
		if tile.multimesh==null:continue
		for i in mini(32,tile.multimesh.instance_count):
			var q:Vector3=(tile.global_transform*tile.multimesh.get_instance_transform(i)).origin
			positions.append([q.x,q.y,q.z])
		out[str(Vector2i(roundi(p.x/grash_tile(grass)),roundi(p.z/grash_tile(grass))))]=positions
	return out
func grash_tile(g:OpenGrass3D)->float:return g.tile_size
func run()->void:
	var v:=PackedFloat32Array()
	for z in 5:
		for x in 5:v.append(float((x*3+z*2+x*z*5)%11)/10.0)
	var height:=Image.create_from_data(5,5,false,Image.FORMAT_RF,v.to_byte_array())
	var mask:=Image.create_empty(5,5,false,Image.FORMAT_R8);mask.fill(Color.WHITE);mask.set_pixel(2,2,Color.BLACK)
	var camera:=Camera3D.new();root.add_child(camera);camera.position=Vector3(0,7,0);camera.make_current()
	var grass:=OpenGrass3D.new();root.add_child(grass)
	grass.apply_preset("lawn")
	grass.quality="custom";grass.radius=28.0;grass.density=300.0;grass.density_scale=.80;grass.full_density_distance=6.0;grass.tile_size=4.0;grass.lod_bias=0
	grass.blade_height=.12;grass.blade_width=.009;grass.clumping=.08;grass.horizon_culling=false
	grass.exact_triangle_surface=true;grass.strict_mask_bounds=true;grass.external_contact_only=true
	grass.heightmap=ImageTexture.create_from_image(height);grass.terrain_rect=Rect2(-4,-4,8,8);grass.height_scale=6.0
	grass.mask=ImageTexture.create_from_image(mask);grass.mask_rect=grass.terrain_rect
	grass.trail_size=16.0;grass.trail_recovery=3.8
	for i in 4:await process_frame
	var error:=0.0
	for z in 33:
		for x in 33:
			var p:=Vector2(-4.0+float(x)*.25,-4.0+float(z)*.25)
			error=maxf(error,absf(grass.height_at(p.x,p.y)-expected(v,p)))
	ck(error<.00002,"actual engine exact triangular source ground at 1089 deterministic posts/subposts")
	ck(grass._material.get_shader_parameter("exact_triangle_surface")==true and grass._material.get_shader_parameter("strict_mask_bounds")==true,"actual patched source shader exact ground and mask uniforms")
	ck(grass.density==300.0 and grass.density_scale==.80 and grass.radius==28.0 and grass.full_density_distance==6.0 and grass.lod_bias==0 and grass.tile_size==4.0,"fixed explicit same source quality with no renderer auto downgrade")
	var tri:=0;var blades:=grass.blade_count()
	for tile in grass._tiles:
		if tile.visible and tile.multimesh!=null:tri+=tile.multimesh.instance_count*floori(float(tile.multimesh.mesh.get_faces().size())/3.0)
	ck(blades>0 and tri>0 and grass.find_children("*","CollisionObject3D",true,false).is_empty(),"actual submitted source blades/triangles with zero collision object")
	var first:=tile_prefix(grass)
	camera.position.x=4.4;for i in 3:await process_frame
	var second:=tile_prefix(grass);var common:=0;var mismatches:=0
	for key in first:
		if not second.has(key):continue
		common+=1
		var a:Array=first[key];var b:Array=second[key]
		for i in mini(a.size(),b.size()):
			if a[i]!=b[i]:mismatches+=1
	ck(common>0 and mismatches==0,"actual world-root source LOD prefix remains identical after camera tile transition")
	ck(is_equal_approx(grass._trails.cell(),.03125),"actual 3.125cm trail cells fixed 16m window/512 source pixels")
	var contact:=Vector3(4.4,grass.height_at(4.4,0),0);grass.set_tread_focus(contact)
	grass.flatten_tread_at(contact,.04,Vector2.RIGHT,.9)
	var amount:=grass.flattened_at(contact);var outside:=grass.flattened_at(contact+Vector3(0,0,.18))
	ck(amount>.40 and outside<.01,"actual small source trail API localized, no broad fake disc")
	var fake:=OpenGrassBody3D.new();root.add_child(fake);fake.position=contact+Vector3(0,0,1.0)
	for i in 3:await process_frame
	ck(root.get_tree().get_nodes_in_group("open_grass_body").size()==1 and int(grass._material.get_shader_parameter("body_count"))==0 and grass.flattened_at(fake.position)==0.0,"external-only mode rejects even existing automatic body group stamps")
	fake.queue_free()
	print("OPENGRASS_ACTUAL_API "+JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"engine":Engine.get_version_info(),"actual_height_samples":1089,"max_height_error_m":error,"submitted_blades":blades,"submitted_triangles":tri,"tiles":grass._tiles.size(),"overlap_tiles":common,"prefix_mismatches":mismatches,"trail_cell_m":grass._trails.cell(),"trail_at":amount,"outside_trail":outside,"failures":failures,"checks":checks,"raster_qualified":false}))
	quit(1 if failures>0 else 0)
