extends SceneTree
# Actual Godot imported official source mesh/material/transform witness.
const SPECS:Dictionary={"hazel-shrub":[2554,1070],"rowan":[5598,2064],"sedge-tuft":[1002,280],"common-reed":[4040,72],"lawn-tufts":[1024,256],"wildflower-patch":[1236,500],"meadow-grass-patch":[2030,304]}
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func run()->void:
	var report:Array[Dictionary]=[]
	for name:String in SPECS:
		for lod:int in ([0,1,2] if name=="lawn-tufts" else [1,2]):
			var path:="res://assets/models/irish_mosaic/%s/%s_lod%d.glb"%[name,name,lod]
			var source:=load(path) as PackedScene
			ck(source!=null,"real imported PackedScene "+path)
			if source==null:continue
			var n:=source.instantiate() as Node3D
			var meshes:=n.find_children("*","MeshInstance3D",true,false)
			var rows:Array[Dictionary]=[]
			var tris:=0;var solid:=0;var mask_surfaces:=0;var material_count:=0;var texture_count:=0
			var bounds:=AABB();var first:=true
			for child in meshes:
				var mi:=child as MeshInstance3D
				if mi==null or mi.mesh==null:continue
				var pose:=mi.transform
				var parent:=mi.get_parent() as Node3D
				while parent!=null and parent!=n:
					pose=parent.transform*pose;parent=parent.get_parent() as Node3D
				var box:=pose*mi.mesh.get_aabb()
				bounds=box if first else bounds.merge(box);first=false
				var surfaces:Array[Dictionary]=[]
				for k in mi.mesh.get_surface_count():
					var arr:=mi.mesh.surface_get_arrays(k)
					var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
					var count:=floori(float(indices.size() if not indices.is_empty() else arr[Mesh.ARRAY_VERTEX].size())/3.0)
					tris+=count
					var mat:=mi.mesh.surface_get_material(k) as StandardMaterial3D
					if mat==null:continue
					material_count+=1
					if mat.albedo_texture!=null:texture_count+=1
					if mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
						mask_surfaces+=1
						var import_path:=mat.albedo_texture.resource_path+".import" if mat.albedo_texture!=null else ""
						var import_text:=FileAccess.get_file_as_string(import_path) if FileAccess.file_exists(import_path) else ""
						ck(is_equal_approx(mat.alpha_scissor_threshold,.5) and "mipmaps/preserve_alpha_test_coverage=true" in import_text and "mipmaps/alpha_test_threshold=0.5" in import_text,"actual source preserved matching alpha mip coverage "+name+" "+str(lod))
					var bark:bool="bark" in mat.resource_name
					if (name=="hazel-shrub" and bark and (str(mi.name).begins_with("stems") or str(mi.name).begins_with("stool"))) or (name=="rowan" and bark and str(mi.name).begins_with("trunk")):solid+=count
					surfaces.append({"name":mat.resource_name,"triangles":count,"mask":int(mat.transparency),"albedo":mat.albedo_texture.resource_path if mat.albedo_texture!=null else "","normal":mat.normal_texture.resource_path if mat.normal_texture!=null else ""})
				rows.append({"name":str(mi.name),"bounds":v(box.size),"surfaces":surfaces})
			ck(tris==(4096 if lod==0 else int(SPECS[name][lod-1])),"actual exact imported source triangle count "+name+" "+str(lod))
			ck(not first and bounds.size.y>.04 and bounds.size.x>.10 and bounds.size.z>.10 and absf(bounds.position.y)<.8,"real metre bounds/root "+name+" "+str(lod))
			ck(material_count>0 and texture_count==material_count and mask_surfaces>0,"actual material surfaces + provider alpha atlas "+name+" "+str(lod))
			if name in ["hazel-shrub","rowan"]:ck(solid>0,"actual original bark-only source wood surfaces available "+name+" "+str(lod))
			report.append({"name":name,"lod":lod,"triangles":tris,"bounds":v(bounds.size),"root":v(bounds.position),"source_wood_triangles":solid,"mask_surfaces":mask_surfaces,"materials":material_count,"textured":texture_count,"nodes":rows})
			n.free()
	print("IRISH_MOSAIC_ASSET_IMPORT "+JSON.stringify({"godot":Engine.get_version_info(),"assets":report,"failures":failures}))
	quit(1 if failures>0 else 0)
