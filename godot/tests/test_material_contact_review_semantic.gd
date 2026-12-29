extends SceneTree
## Pure synthetic regression for QA observer reference ownership only.
## No actual rendered game frame, solver contact or native art claim.
const Observer=preload("res://scripts/material_contact_review_semantic_qa.gd")
func _initialize()->void:call_deferred("run")
func check(v:bool,msg:String)->bool:
	print("PASS " if v else "FAIL ",msg);return v
func make_emitter(piece:Mesh,amount:int,scale:float)->CPUParticles3D:
	var c:=CPUParticles3D.new();c.amount=amount;c.scale_amount_min=.5;c.scale_amount_max=scale;c.mesh=piece;return c
func run()->void:
	var good:=true
	var b:=ImpactSpectacle.new();root.add_child(b)
	var dust:=QuadMesh.new();var dm:=ShaderMaterial.new();dm.shader=preload("res://shaders/impact_dust.gdshader");dust.material=dm
	b.add_child(make_emitter(dust,67,2.1));b.add_child(Node3D.new())
	var piece:Mesh=ImpactContactAtlas.quad(0,.044,.063,Color.WHITE,.95)
	b.add_child(make_emitter(piece,47,1.3))
	b.actual_chip_sprite={"type":"QuadMesh","actual_particle_count":47,"actual_scale_max":1.3,"texture_only":true,"sprite_shader":"res://shaders/impact_contact_sprite.gdshader","source_atlas":"res://assets/impact_fx/contact_chips.png"}
	var actual:Dictionary=Observer.resolve(b)
	good=check(actual.valid and actual.actual_candidate_count==1 and actual.actual_mesh=="QuadMesh","semantic texture emitter after non-particle child") and good
	var j:=JSON.stringify(actual);var decoded:Variant=JSON.parse_string(j)
	good=check(decoded is Dictionary and decoded.observed_particle_children.size()==2 and not decoded.observed_particle_children[1].has("observed_particle_children"),"actual observer output has no self-reference and parses full child array") and good
	b.add_child(make_emitter(piece,47,1.3))
	var ambiguous:Dictionary=Observer.resolve(b)
	good=check(not ambiguous.valid and ambiguous.actual_candidate_count==2,"ambiguous actual-like fixture correctly refused") and good
	root.remove_child(b);b.free()
	var stock:=ImpactSpectacle.new();root.add_child(stock)
	stock.add_child(make_emitter(dust,67,2.1))
	var box:=BoxMesh.new();box.material=StandardMaterial3D.new();stock.add_child(make_emitter(box,73,1.67))
	stock.actual_chip_sprite={"type":"BoxMesh","actual_particle_count":73,"actual_scale_max":1.67,"texture_only":false}
	var old:Dictionary=Observer.resolve(stock);var od:Variant=JSON.parse_string(JSON.stringify(old))
	good=check(old.valid and old.actual_candidate_count==1 and old.actual_mesh=="BoxMesh" and od is Dictionary and not od.observed_particle_children[1].has("observed_particle_children"),"stock synthetic selection and acyclic output") and good
	root.remove_child(stock);stock.free();quit(0 if good else 1)
