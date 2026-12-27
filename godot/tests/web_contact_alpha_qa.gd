extends SceneTree
# Actual staged imported alpha bytes, not source sidecar labels. Test the
# texture's base level and mip availability; transparent RGB edge prep is OK.
func _initialize()->void:
 for path in ["res://assets/surface_fx/contact_atlas.png","res://assets/impact_fx/contact_chips.png"]:
  var source:=Image.load_from_file(path)
  var tex:=load(path) as Texture2D
  assert(source!=null and tex!=null)
  var imported:=tex.get_image()
  assert(imported!=null and imported.get_size()==source.get_size() and imported.has_mipmaps())
  imported.clear_mipmaps();source.convert(Image.FORMAT_RGBA8);imported.convert(Image.FORMAT_RGBA8)
  var expected:=source.get_data();var actual:=imported.get_data()
  assert(expected.size()==actual.size())
  for i in range(3,expected.size(),4):assert(expected[i]==actual[i])
  print("PASS Actual exact source alpha and mipmaps in Web staging ",path)
 quit(0)
