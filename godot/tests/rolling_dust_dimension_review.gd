extends SceneTree
# Actual public practice/play path: use the real developer sandbox entitlement
# to select both stock tires, same source and normal launch input. No body
# injection, fabricated impact, score, or persistent profile unlock.
const Dev=preload("res://scripts/developer_sandbox_session.gd")
var failures:=0
var checks:=0
var g:Node3D
var visual:bool="--dust-native-capture" in OS.get_cmdline_user_args()
var legacy:bool="--legacy-rolling-dust" in OS.get_cmdline_user_args()
var id:="child_bike"
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
 for i in n:await physics_frame
func snap(name:String)->void:
 if not visual:return
 paused=true
 await process_frame
 await RenderingServer.frame_post_draw
 var output:=OS.get_environment("DINGLE_NATIVE_OUTPUT")
 if output.is_empty():output="user://dust-review"
 DirAccess.make_dir_recursive_absolute(output)
 var img:=root.get_texture().get_image()
 check(img!=null and img.get_width()>=1280 and img.get_height()>=720 and img.save_png(output+"/"+name+".png")==OK,"real native 720p running contact framebuffer "+name)
 paused=false
func snapshot(label:String)->Dictionary:
 var fx:TireTerrainFX=g.terrain_fx
 var p:Vector3=g.tire.global_position;var vel:Vector3=g.tire.linear_velocity;var eye:Vector3=g.camera.global_position
 var row:Dictionary={"label":label,"actual_tire":id,"recordless_practice":g.career.progress.developer_sandbox,"time_s":g.time,"actual_path_m":g.total_path,"score":g.stage_score,"actual_body":[p.x,p.y,p.z],"actual_velocity":[vel.x,vel.y,vel.z],"actual_camera":[eye.x,eye.y,eye.z],"actual_camera_basis_z":var_to_str(g.camera.global_basis.z),"lens":g.camera.lens.snapshot(),"actual_contact_metrics":fx.metrics.duplicate(true),"actual_dust":fx.rolling_dust_snapshot(),"actual_tire_mass_kg":g.tire.mass}
 print("ACTUAL DUST PRESENTATION ",JSON.stringify(row));return row
func run()->void:
 if "--dust-suv" in OS.get_cmdline_user_args():id="suv"
 Dev.enabled=true
 g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(7)
 check(g.world.regional_profile is IrishDingleSourcePilot and g.world.regional_profile.loaded,"true source Irish terrain loaded")
 check(g.career.progress.developer_sandbox and g.career.read_only and g.state=="READY","actual in-memory recordless development practice")
 g._select_tire(6 if id=="suv" else 0);await ticks(7)
 var spec:Dictionary=g.effective_spec()
 check(g.career.selected_id==id and absf(g.tire.mass-float(spec.mass))<.001,"actual UI selector selected original physical "+id)
 var wall=g.world.dingle_pilot_art.source_wall
 check(wall!=null and bool(wall.report.exact_render_collision_vertex_array),"exact source physical wall present")
 if failures>0:quit(1);return
 var p:Vector3=g.tire.global_position;var midpoint:Vector2=(wall.a+wall.b)*.5
 var d:=midpoint-Vector2(p.x,p.z)
 g.aim_slider.value=fposmod(rad_to_deg(atan2(d.y,d.x))+90.,360.)
 g.power_slider.value=clampf(7.,g.power_slider.min_value,g.power_slider.max_value)
 await physics_frame
 var shots:int=g.shots;g.slow_enabled=false;g.launch()
 check(g.state=="RUNNING" and g.shots==shots-1,"actual legal public input launch, no injected velocity")
 var recorded:=false;var wall_recorded:=false
 for i in 3000:
  await physics_frame
  if g.state!="RUNNING":break
  var fx:TireTerrainFX=g.terrain_fx
  if not recorded and g.time>=1.40 and fx.live and float(fx.metrics.get("solver_patch_ns",0.))>0.:
   var row:=snapshot("actual_rolling_ground_contact")
   var dust:Dictionary=row.actual_dust;var pres:Dictionary=dust.presentation
   check(bool(dust.physical_style)!=legacy and dust.solid_clumps==0 and dust.capacity in [22,42] and bool(pres.visual_only),"actual selected fine billboard presentation; no solid rolling clumps")
   check(bool(fx.metrics.grounded) and float(fx.metrics.solver_patch_ns)>0. and float(fx.metrics.speed_mps)>.8,"actual ground body and positive Jolt patch driving visual dust")
   if not legacy:
    check(is_equal_approx(float(pres.actual_tire_mass_kg),g.tire.mass) and is_equal_approx(float(pres.actual_tire_width_m),float(spec.width)) and is_equal_approx(float(pres.actual_tire_radius_m),float(spec.radius)),"actual physical dimension and observed contact source values")
    if id=="child_bike":check(float(pres.max_billboard_diameter_m)<.30 and float(pres.alpha)<.30,"child bike ordinary dust stays visibly smaller than actual wheel and softly translucent")
    else:check(float(pres.quad_m)>.25 and float(pres.alpha)<.48,"SUV has a proportionate larger but still fine translucent plume")
   if visual:check(float(dust.actual_quad_m)>0. and float(dust.actual_alpha)>0. and bool(dust.emitting),"actual live native particle scale/alpha and emission")
   await snap("01-actual-rolling-ground-contact")
   recorded=true
  if recorded and not wall_recorded:
   for c in g.tire.surface_manifolds:
    if c.collider==wall.body and wall.is_source_shape(int(c.get("collider_shape",-1))) and float(c.impulse)>.00001:
     print("ACTUAL DUST WALL SOLVER ",JSON.stringify({"body":id,"time_s":g.time,"path_m":g.total_path,"impulse_ns":c.impulse,"incoming":str(c.incoming),"after":str(c.velocity),"shape":c.collider_shape,"actual_wall_source_shape":true}))
     snapshot("actual_source_wall_contact")
     await snap("02-actual-source-wall-contact")
     wall_recorded=true;break
  if recorded and wall_recorded:break
  if recorded and g.time>4.5:break
 check(recorded,"actual ordinary ground contact capture witnessed for "+id)
 if id=="child_bike":check(wall_recorded,"actual ordinary child bicycle physical source wall hit retained")
 Dev.enabled=false
 print("ACTUAL DIMENSIONED ROLLING DUST QA ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
