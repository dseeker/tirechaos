extends SceneTree
# Resource checks only, no substitute for actual physical/rendered impact.
func _initialize()->void:
 assert(ImpactContactAtlas.enabled())
 for row in 6:
  var mesh:=ImpactContactAtlas.quad(row,.045,.02)
  assert(mesh is QuadMesh and mesh.surface_get_material(0) is ShaderMaterial)
  var mat:=mesh.surface_get_material(0) as ShaderMaterial
  var tex:=mat.get_shader_parameter("chip_atlas") as Texture2D
  assert(tex.get_size()==Vector2(384,576) and mat.get_shader_parameter("atlas_row")==row)
 var pres:=ImpactSpectacle.chip_presentation(0,.40,3.,false)
 assert(pres.texture_only and pres.max_chip_length_m<.09)
 var rubber:=TireTerrainFX.rubber_fleck_presentation(.4,3.,false)
 assert(rubber.texture_only and rubber.max_chip_length_m<.09)
 var dormant:=WebGroundFlecks.new();root.add_child(dormant)
 dormant.configure(LabArena.material(Color.WHITE,0.,.9))
 assert(dormant.source_sprite and dormant.meshes[0].mesh is QuadMesh)
 print("PASS Actual alpha-sprite resource bound for wood metal mineral rubber feather ember and dormant Web fallback")
 quit(0)
