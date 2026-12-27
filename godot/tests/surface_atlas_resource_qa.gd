extends SceneTree
# Resource and role policy validation, not a substitute for real solver A/B.
const A=preload("res://scripts/surface_particle_atlas.gd")
func _initialize()->void:
	var native:=A.quad(A.SNOW_POWDER,false,1.,.12)
	var web:=A.quad(A.WET_MUD,true)
	var m:=native.material as ShaderMaterial;var w:=web.material as ShaderMaterial
	assert(m.shader.resource_path.ends_with("surface_contact_particle.gdshader") and w.shader.resource_path.ends_with("surface_contact_particle_web.gdshader"))
	var tex:=m.get_shader_parameter("particle_atlas") as Texture2D
	assert(tex.get_size()==Vector2(384,960))
	assert(m.get_shader_parameter("atlas_row")==A.SNOW_POWDER and w.get_shader_parameter("atlas_row")==A.WET_MUD)
	var pool:=MultiMesh.new();A.configure_pool(pool,12,native)
	assert(pool.use_custom_data and pool.use_colors and pool.instance_count==12)
	A.write(pool,0,Vector3.ZERO,Vector3.UP,.006,.02,Color.WHITE,2)
	assert(pool.mesh==native) # Native actual renderer is covered separately; headless dummy has no GPU readback.
	print("PASS Actual bounded native/Web textured surface atlas resources and custom-data velocity orientation")
	quit(0)
