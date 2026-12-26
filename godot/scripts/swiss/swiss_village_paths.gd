class_name SwissVillagePaths
extends Node3D
## Fictional local footpath networks join existing fixed structures on real
## surveyed terrain. Render-only surface; no terrain/target changes.
var world:SwissTerrain
var footprints:Dictionary
var networks:Dictionary={}
var rendered:Dictionary={}
var path_material:ShaderMaterial
var last_active:=""
var segments:=0
func configure(terrain:SwissTerrain,records:Dictionary)->void:
	world=terrain;footprints=records
	path_material=ShaderMaterial.new();path_material.shader=preload("res://shaders/swiss_village_path.gdshader")
	path_material.set_shader_parameter("dirt",preload("res://assets/terrain/grass_path_2_albedo.jpg"))
	path_material.set_shader_parameter("dirt_normal",preload("res://assets/terrain/grass_path_2_normal.jpg"))
	path_material.set_shader_parameter("dirt_roughness",preload("res://assets/terrain/grass_path_2_roughness.jpg"))
	for v in SwissTerrain.VALLEYS:
		var name_prefix:String=v.name
		var connected:Array[Dictionary]=[];var waiting:Array[Dictionary]=[]
		for id in records:
			if id==name_prefix+"Church":connected.append(records[id])
			elif id.begins_with(name_prefix+"Chalet"):waiting.append(records[id])
		var routes:Array[Dictionary]=[]
		while not connected.is_empty() and not waiting.is_empty():
			var best:=INF;var idx:=0;var from:Dictionary={}
			for a in connected:
				for i in waiting.size():
					var d:float=a.center.distance_squared_to(waiting[i].center)
					if d<best:best=d;idx=i;from=a
			var to:Dictionary=waiting[idx];waiting.remove_at(idx);connected.append(to)
			var direction:Vector2=(to.center-from.center).normalized()
			var a2:Vector2=from.center+direction*(maxf(from.size.x,from.size.y)*.55+.6)
			var b2:Vector2=to.center-direction*(maxf(to.size.x,to.size.y)*.55+.6)
			if a2.distance_to(b2)>2.0:routes.append({"a":a2,"b":b2});segments+=1
		networks[v.name]={"center":world.local_from_lv95(v.lv95),"routes":routes}
func sync(p:Vector3)->void:
	var name_key:="";var best:=420.0
	for key in networks:
		var d:float=networks[key].center.distance_to(Vector2(p.x,p.z))
		if d<best:name_key=key;best=d
	if name_key==last_active:return
	last_active=name_key
	for key in rendered:
		rendered[key].queue_free()
	rendered.clear()
	if name_key.is_empty():return
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for route in networks[name_key].routes:
		var a:Vector2=route.a;var b:Vector2=route.b;var length:=a.distance_to(b);var n:=maxi(2,ceili(length/1.1))
		var direction:Vector2=(b-a).normalized();var side:=Vector2(-direction.y,direction.x)
		var prev:Array[Vector3]=[]
		for i in range(n+1):
			var t:=float(i)/float(n);var center:=a.lerp(b,t)+side*sin(t*PI)*sin(a.x*.041+a.y*.029)*minf(5.2,length*.10)
			var row:Array[Vector3]=[]
			for j in [-1,0,1]:
				var q:=center+side*float(j)*(1.55+.18*sin(t*12.0+a.x*.3))
				row.append(Vector3(q.x,world.height(q.x,q.y)+.035,q.y))
			if i>0:
				for j in [0,1]:
					for record in [[prev[j],j],[row[j],j],[prev[j+1],j+1],[prev[j+1],j+1],[row[j],j],[row[j+1],j+1]]:
						var v:Vector3=record[0];var weight:=1.0 if record[1]==1 else 0.0
						st.set_color(Color(weight,weight,weight));st.set_uv(Vector2(v.x,v.z)*.58);st.set_normal(world.normal_at(v.x,v.z));st.add_vertex(v)
			prev=row
	st.generate_tangents();var mesh:=st.commit();var m:=MeshInstance3D.new();m.name="LocalSurveyFootpaths";m.mesh=mesh;m.material_override=path_material
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(m);rendered[name_key]=m
