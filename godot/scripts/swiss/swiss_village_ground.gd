class_name SwissVillageGround
extends Node3D
## Optional visually grounded cobbled doorstep aprons and low botanical
## clumps. No new collision/scoring. All heights sampled actual Swiss terrain.
var world:SwissTerrain
var footprints:Dictionary={}
var networks:Dictionary={}
var active:=""
var active_mesh:MeshInstance3D
var plants:MultiMeshInstance3D
var plant_mesh:Mesh
var plant_anchor:=Vector3.ZERO
var apron_material:ShaderMaterial
var apron_samples:Array[Vector3]=[]
var plant_samples:Array[Vector3]=[]
var total_aprons:=0
var peak_plant_count:=0
const PLANT_CAP:=680
func configure(terrain:SwissTerrain,records:Dictionary,paths:SwissVillagePaths)->void:
	world=terrain;footprints=records
	apron_material=ShaderMaterial.new()
	apron_material.shader=preload("res://shaders/swiss_village_apron.gdshader")
	var folder:="res://assets/terrain/swiss_village_realist/"
	for role in ["albedo","normal","roughness"]:apron_material.set_shader_parameter(role+"_map",load(folder+"grassy_cobblestone_"+role+".jpg"))
	for v in SwissTerrain.VALLEYS:
		var list:Array[Dictionary]=[]
		for id in records:
			if not id.begins_with(v.name):continue
			var f:Dictionary=records[id]
			if f.kind!="house":continue
			# Connect both pre-existing facade doors to short cobbled shoulders.
			for sign_z in [-1,1]:
				var side:=Vector2(1,0).rotated(-f.yaw);var direction:=Vector2(0,float(sign_z)).rotated(-f.yaw)
				var center:Vector2=f.center+direction*(f.size.y*.5+1.5)
				var width:=minf(f.size.x*.54,4.4);var length:=2.8
				if world.normal_at(center.x,center.y).y<.83:continue
				list.append({"c":center,"side":side,"direction":direction,"width":width,"length":length,"id":id})
				total_aprons+=1
		networks[v.name]={"center":world.local_from_lv95(v.lv95),"aprons":list,"routes":paths.networks[v.name].routes}
	_configure_plants()
func _configure_plants()->void:
	var obj:Node=load("res://assets/irish_surface/grass_medium_01.glb").instantiate()
	var variants:=obj.find_children("*","MeshInstance3D",true,false)
	if variants.is_empty():obj.free();return
	var m:Mesh=variants[0].mesh.duplicate()
	obj.free()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/irish_vegetation_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/irish_vegetation.gdshader")
	mat.set_shader_parameter("plant_color",load("res://assets/irish_surface/grass_medium_01_color.png"))
	if not WebProfile.compatibility():
		mat.set_shader_parameter("plant_normal",load("res://assets/irish_surface/grass_medium_01_normal.jpg"))
		mat.set_shader_parameter("plant_orm",load("res://assets/irish_surface/grass_medium_01_orm.jpg"))
	mat.set_shader_parameter("height_m",m.get_aabb().size.y);mat.set_shader_parameter("lod_near",38.0);mat.set_shader_parameter("lod_far",65.0)
	for i in m.get_surface_count():m.surface_set_material(i,mat)
	plant_mesh=WebProfile.reduced_mesh(m,180,false)
	var a:=plant_mesh.get_aabb();plant_anchor=Vector3(a.get_center().x,a.position.y,a.get_center().z)
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=plant_mesh;mm.instance_count=PLANT_CAP;mm.visible_instance_count=0
	plants=MultiMeshInstance3D.new();plants.name="RealLowVillageBotanicalEdges";plants.multimesh=mm;plants.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(plants)
func _blocked(q:Vector2,routes:Array)->bool:
	for f in footprints.values():
		var p:Vector2=(q-f.center).rotated(f.yaw)
		if absf(p.x)<f.size.x*.5+.85 and absf(p.y)<f.size.y*.5+.65:return true
	for route in routes:
		var closest:=Geometry2D.get_closest_point_to_segment(q,route.a,route.b)
		if closest.distance_squared_to(q)<3.8:return true
	return false
func sync(p:Vector3)->void:
	var chosen:="";var best:=320.0
	for key in networks:
		var d:float=networks[key].center.distance_to(Vector2(p.x,p.z))
		if d<best:best=d;chosen=key
	if chosen==active:return
	active=chosen;apron_samples.clear();plant_samples.clear()
	if is_instance_valid(active_mesh):active_mesh.queue_free();active_mesh=null
	if is_instance_valid(plants):plants.multimesh.visible_instance_count=0
	if chosen.is_empty():return
	_emit_aprons(networks[chosen].aprons)
	_emit_plants(networks[chosen])
func _emit_aprons(list:Array)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for apron in list:
		var width:float=apron.width;var length:float=apron.length
		var grid:=PackedVector3Array();var weights:=PackedFloat32Array();var nx:=8;var nz:=6
		for z in range(nz+1):
			for x in range(nx+1):
				var u:=float(x)/nx-.5;var v:=float(z)/nz-.5
				var q:Vector2=apron.c+apron.side*u*width+apron.direction*v*length
				grid.append(Vector3(q.x,world.height(q.x,q.y)+.028,q.y))
				weights.append(clampf(minf(.5-absf(u),.5-absf(v))*5.,0.,1.))
		for z in nz:
			for x in nx:
				var a:=z*(nx+1)+x
				for i in [a,a+nx+1,a+1,a+1,a+nx+1,a+nx+2]:
					var v:=grid[i]
					st.set_uv(Vector2(v.x,v.z)*.74);st.set_color(Color(weights[i],weights[i],weights[i]));st.set_normal(world.normal_at(v.x,v.z));st.add_vertex(v)
					apron_samples.append(v)
	if apron_samples.is_empty():return
	st.generate_tangents()
	active_mesh=MeshInstance3D.new();active_mesh.name="RealSurveyCobbledDoorAprons";active_mesh.mesh=st.commit();active_mesh.material_override=apron_material
	active_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(active_mesh)
func _emit_plants(region:Dictionary)->void:
	if not is_instance_valid(plants):return
	var r:=RandomNumberGenerator.new();r.seed=posmod(active.hash(),2147483647)
	var count:=0
	for apron in region.aprons:
		# Low real flora around both edges of the apron, no fence walls or
		# large fake obstacles; physically rooted on genuine grass.
		for trial in 35:
			if count>=PLANT_CAP:break
			var side:float=-1. if trial%2==0 else 1.
			var q:Vector2=apron.c+apron.side*side*(apron.width*.5+r.randf_range(.35,2.1))+apron.direction*r.randf_range(-2.2,3.8)
			if _blocked(q,region.routes) or world.surface_kind(q.x,q.y)!="GRASS" or world.normal_at(q.x,q.y).y<.83:continue
			var y:=world.height(q.x,q.y);var size:=r.randf_range(.17,.34)/maxf(.05,plant_mesh.get_aabb().size.y)
			var basis:=Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*size)
			var pos:=Vector3(q.x,y+.012,q.y)
			plants.multimesh.set_instance_transform(count,Transform3D(basis,pos-basis*plant_anchor));plant_samples.append(pos);count+=1
	plants.multimesh.visible_instance_count=count;peak_plant_count=maxi(peak_plant_count,count)
