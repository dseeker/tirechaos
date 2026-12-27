extends SceneTree
# Actual native career stage, eligibility fixture only; ordinary launch via real controls.
# Fixed inspection camera is explicitly detached and separate from real gameplay.
var checks:=0
var bad:=0
var g:Node3D
var w:MountainWorld
var p:MontanaiaPilotTerrain
var patch:RefCounted
var source_entries:=0
var collar_entries:=0
var all_ground_entries:=0
var running_seen:=false
var capture_out:=""
var contact_witness:Dictionary={}
var trajectory_samples:Array=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
    checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func source_contact(_rid:RID,body:Node,body_shape:int,_local:int)->void:
    if body!=w.surface:return
    all_ground_entries+=1
    if patch==null:return
    var owner:=w.surface.shape_owner_get_owner(w.surface.shape_find_owner(body_shape))
    if owner==patch.near_shape:
        source_entries+=1
        var speed:float=g.tire.linear_velocity.length()
        if contact_witness.is_empty() and g.state=="RUNNING":
            contact_witness={"entry":source_entries,"path_m":g.total_path,"speed_mps":speed,"tire_position":str(g.tire.global_position),"collider":str(body.name),"shape_index":body_shape,"velocity":str(g.tire.linear_velocity)}
            print("MONTANAIA SOURCE CONTACT TRACE ",JSON.stringify(contact_witness))
    if owner==patch.collar_shape:collar_entries+=1
func ray(q:Vector2)->Dictionary:
    var y:=p.collision_height(q.x,q.y)
    var query:=PhysicsRayQueryParameters3D.create(Vector3(q.x,y+180.,q.y),Vector3(q.x,y-150.,q.y),1)
    # This is isolated source collision QA only, not a gameplay ray. Exclude all other bodies;
    # terrain shape owner identifies actual original-source/collar or original DTM.
    var exclude:Array[RID]=[]
    for b in w.find_children("*","CollisionObject3D",true,false):
        if b!=w.surface:exclude.append(b.get_rid())
    query.exclude=exclude
    var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty() or hit.get("collider")!=w.surface:return {}
    var owner:=w.surface.shape_owner_get_owner(w.surface.shape_find_owner(hit.shape))
    return {"abs_error_m":absf(float(hit.position.y)-y),"source_shape":patch!=null and owner==patch.near_shape,"collar_shape":patch!=null and owner==patch.collar_shape,"owner":str(owner.name)}
func prior_physical_witness()->void:
    if patch==null:return
    var full_tiles:=0;var hidden:=0
    var stream:=w.regional_stream
    for key in stream.fine:
        if not stream._source_full_cut_tile(key):continue
        full_tiles+=1
        var item:Dictionary=stream.fine[key]
        if is_instance_valid(item.shape) or item.visual.mesh.get_surface_count()!=0:hidden+=1
    check(full_tiles>0 and hidden==0,"fully replaced streamed terrain tile has no old visual or collision mesh")
    var n:=0;var max_err:=0.;var source_hit:=0;var collar_hit:=0;var wrong:=0
    var rng:=RandomNumberGenerator.new();rng.seed=221208
    for i in 84:
        var q:=Vector2(rng.randf_range(-93.5,105.5),rng.randf_range(-154.5,108.5))
        var d:=ray(q)
        if d.is_empty():wrong+=1;continue
        n+=1;max_err=maxf(max_err,d.abs_error_m)
        if d.source_shape:source_hit+=1
        elif d.collar_shape:collar_hit+=1
        else:wrong+=1
    # True solver ray at original legal summit, actual source mesh is the supporting shape.
    var launch:=ray(Vector2(-12,0));check(not launch.is_empty() and launch.source_shape and launch.abs_error_m<.02,"actual Jolt top ray hits source mesh at unchanged legal summit")
    check(n==84 and wrong==0 and source_hit>10 and collar_hit>10 and max_err<.025,"84 original source/collar physical rays, exact mesh query support and no underlying DTM collision")
    # Inspect actual interface from both sides with source mesh/static collar plus streamed original 1m terrain.
    var points:Array[Vector2]=[Vector2(-94.,-40.),Vector2(106.,-40.),Vector2(0.,-155.),Vector2(0.,109.)]
    var outward:Array[Vector2]=[Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]
    var seams:=0;var bad_seam:=0;var seam_max:=0.
    for i in points.size():
        var q:=points[i]
        w.sync_region(Vector3(q.x,p.height(q.x,q.y),q.y),Vector3.ZERO)
        for t in 3:await physics_frame
        for sign0 in [-1.,1.]:
            for dx in [.15,.45,1.2]:
                var r:=q+outward[i]*float(sign0)*float(dx);var d:=ray(r)
                if d.is_empty():bad_seam+=1;continue
                seams+=1;seam_max=maxf(seam_max,d.abs_error_m)
                if sign0<0. and not d.collar_shape:bad_seam+=1
                if sign0>0. and (d.collar_shape or d.source_shape):bad_seam+=1
    check(seams==24 and bad_seam==0 and seam_max<.025,"24 actual Jolt seam rays, inside collar/outside exact original terrain, no gap or ghost collision")
    w.sync_region(Vector3(-12.,p.height(-12.,0.),0.),Vector3.ZERO)
    for i in 3:await physics_frame
    print("MONTANAIA SOURCE ACTUAL RAYS ",JSON.stringify({"source":source_hit,"collar":collar_hit,"inside_max_error_m":max_err,"seams":seams,"seam_max_error_m":seam_max,"wrong":wrong+bad_seam,"launch":launch,"source_patch":patch.snapshot()}))
func expanded_physical_witness()->void:
    var stream:=w.regional_stream
    var full_tiles:=0;var hidden:=0
    for key in stream.fine:
        if not stream._source_full_cut_tile(key):continue
        full_tiles+=1
        var item:Dictionary=stream.fine[key]
        if is_instance_valid(item.shape) or item.visual.mesh.get_surface_count()!=0:hidden+=1
    check(hidden==0,"fully replaced streamed terrain has no old visual or collision mesh")
    check(int(patch.cover_count)==114250 and int(patch.snapshot().near_triangles)==780000 and int(patch.snapshot().collar_triangles)==128945,"actual verified expanded source geometry and digital footprint")
    var rng:=RandomNumberGenerator.new();rng.seed=221208
    var n:=0;var source_hit:=0;var collar_hit:=0;var bad_ray:=0;var max_err:=0.
    for i in 400:
        if n>=120:break
        var q:=Vector2(rng.randf_range(-180.5,206.5),rng.randf_range(-291.5,162.5))
        if not patch.covers(q.x,q.y):continue
        var d:=ray(q)
        n+=1
        if d.is_empty():bad_ray+=1;continue
        max_err=maxf(max_err,d.abs_error_m)
        if d.source_shape:source_hit+=1
        elif d.collar_shape:collar_hit+=1
        else:bad_ray+=1
    var launch:=ray(Vector2(-12,0));check(not launch.is_empty() and launch.source_shape and launch.abs_error_m<.02,"actual unchanged legal summit supported by expanded source collision")
    check(n==120 and bad_ray==0 and source_hit>40 and collar_hit>15 and max_err<.025,"120 actual expanded source/collar Jolt rays no underlying old DTM collision")
    var points:Array[Vector2]=[Vector2(-157.5,0),Vector2(-112,-164.5),Vector2(-38.5,-281),Vector2(125.5,-235),Vector2(183,-127.5),Vector2(137,36.5),Vector2(64.5,152),Vector2(-100,106.5)]
    var outward:Array[Vector2]=[Vector2.UP,Vector2.LEFT,Vector2.UP,Vector2.UP,Vector2.RIGHT,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]
    var seam_count:=0;var seam_bad:=0;var seam_err:=0.
    for i in points.size():
        var q:=points[i]
        w.sync_region(Vector3(q.x,p.height(q.x,q.y),q.y),Vector3.ZERO)
        for t in 3:await physics_frame
        for sign0 in [-1.,1.]:
            for dx in [.15,.35,.45]:
                var r:=q+outward[i]*float(sign0)*float(dx);var d:=ray(r)
                if d.is_empty():seam_bad+=1;continue
                seam_count+=1;seam_err=maxf(seam_err,d.abs_error_m)
                if sign0<0. and (not patch.covers(r.x,r.y) or not d.collar_shape):seam_bad+=1
                if sign0>0. and (patch.covers(r.x,r.y) or d.source_shape or d.collar_shape):seam_bad+=1
    check(seam_count==48 and seam_bad==0 and seam_err<.025,"48 actual irregular DTM-grid outer seam rays, no hidden old or source collision")
    w.sync_region(Vector3(-12.,p.height(-12.,0.),0.),Vector3.ZERO)
    for t in 3:await physics_frame
    print("MONTANAIA EXPANDED ACTUAL RAYS ",JSON.stringify({"source":source_hit,"collar":collar_hit,"inside_max_error_m":max_err,"seams":seam_count,"seam_max_error_m":seam_err,"wrong":bad_ray+seam_bad,"full_cut_tiles":full_tiles,"launch":launch,"source_patch":patch.snapshot()}))
func expanded_mask_at(q:Vector2)->bool:
    # Exact same 1m-cell-center selection recorded in the verified source mask.
    var x:=floorf(q.x)+.5;var z:=floorf(q.y)+.5
    var a:=0.27207336632636103
    var uv:=Vector2(cos(a)*x+sin(a)*z,-sin(a)*x+cos(a)*z)
    return uv.x>=-151.7 and uv.x<=141.7 and uv.y>=-259.9 and uv.y<=129.5
func snapshot_frame(label:String)->void:
    RenderingServer.render_loop_enabled=true
    for i in 3:await process_frame;await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    check(im!=null and not im.is_empty() and im.save_png(capture_out+"/"+label+".png")==OK,"actual native framebuffer "+label)
    var c:=root.get_camera_3d()
    print("MONTANAIA SOURCE FRAME ",JSON.stringify({"label":label,"camera":str(c.global_transform),"fov":c.fov,"tire":str(g.tire.global_transform),"path":g.total_path,"score":g.stage_score,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"source_patch":patch.snapshot() if patch!=null else {}}))
    RenderingServer.render_loop_enabled=false
func inspect()->void:
    paused=true;g.set_process(false);g.set_physics_process(false);g.camera.set_process(false);g.camera.set_physics_process(false)
    for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
    var c:=Camera3D.new();c.process_mode=Node.PROCESS_MODE_ALWAYS;root.add_child(c)
    var lens:=w.exposure.duplicate() as CameraAttributesPhysical
    lens.frustum_near=.12;lens.frustum_far=18000.;lens.frustum_focal_length=30.;c.attributes=lens
    c.current=true
    # Actual mutually identical world-coordinate fixed cameras across two independent runs.
    # No tire movement/score; independent detached source survey inspection.
    for row in [[Vector3(180,1040,130),Vector3(-12,980,0),"01-real-source-wide",30.],[Vector3(-110,1010,40),Vector3(-15,1005,0),"02-real-source-close",45.],[Vector3(-300,1060,-140),Vector3(225,970,0),"03-upper-valley-west",27.],[Vector3(30,670,580),Vector3(0,930,0),"04-lower-valley-uphill",30.]]:
        var eye:Vector3=row[0];var look:Vector3=row[1];lens.frustum_focal_length=float(row[3]);lens.frustum_focus_distance=eye.distance_to(look)
        c.global_position=eye;c.look_at(look)
        check(eye.y>p.height(eye.x,eye.z)+5.,"source inspection camera physically above actual terrain "+str(row[2]))
        if patch!=null:patch.sync_lod(eye)
        await snapshot_frame(str(row[2]))
    c.queue_free();g.camera.current=true
    for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=true
    g.set_process(true);g.set_physics_process(true);g.camera.set_process(true);g.camera.set_physics_process(true)
    paused=false
func target_snapshot()->Dictionary:
    var outside:Dictionary={};var inside:Dictionary={}
    for t in w.targets.get_children():
        # Stable authored seat for all kinds; active animals may graze during prior physics ticks.
        var q:=Vector2(t.graze_origin.x,t.graze_origin.z)
        var row:={"site":str(q),"kind":str(t.kind),"target_id":str(t.target_id)}
        if expanded_mask_at(q):inside[str(t.name)]=row
        else:outside[str(t.name)]=row
    return {"outside":outside,"inside":inside}
func run()->void:
    capture_out=OS.get_environment("MONTANAIA_REGISTERED_NATIVE_OUT")
    RenderingServer.render_loop_enabled=false
    g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
    for i in 4:await physics_frame
    # Only ordinary eligibility to open actual late stage/motorcycle; no run score or hit mutation.
    g.career.progress.clean_stars[0]=2;g.career.progress.clean_stars[1]=2
    g.career.progress.clean_scores[0]=1265;g.career.progress.clean_scores[1]=1900
    if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
    for i in 4:await physics_frame
    w=g.world;p=w.regional_profile as MontanaiaPilotTerrain
    check(p!=null and p.loaded and p.field.samples.size()==6765201,"actual original Montanaia native career measured pilot")
    if p==null:quit(3);return
    patch=p.original_mesh
    var expanded:bool="--dolomite-montanaia-expanded-mesh" in OS.get_cmdline_user_args()
    var requested:bool=expanded or "--dolomite-montanaia-original-mesh" in OS.get_cmdline_user_args()
    check((patch!=null)==requested,"isolated explicit original survey mesh gate, default pilot untouched")
    if requested and patch==null:quit(4);return
    check(expanded and patch!=null and patch.has_method("inside_original"),"actual expanded source selected in both material arms")
    var requested_ortho:bool="--dolomite-montanaia-native-ortho" in OS.get_cmdline_user_args()
    var mat:=w.regional_stream.material as ShaderMaterial
    check(mat!=null and (mat.get_shader_parameter("native_ortho_chroma_enabled")==true)==requested_ortho,"optional verified native orthophoto material explicit, default unchanged")
    var requested_visual_lod:bool="--dolomite-montanaia-measured-visual-lod" in OS.get_cmdline_user_args()
    check((w.regional_stream.montanaia_visual_spacing.size()==256)==requested_visual_lod,"actual measured native visual tessellation opt-in exact, no default change")
    var requested_diagonal:bool="--dolomite-montanaia-measured-diagonal" in OS.get_cmdline_user_args()
    check((w.regional_stream.montanaia_measured_diagonals.size()==256000)==requested_diagonal,"verified measured diagonal bitset explicit, same source geometry")
    if DisplayServer.get_name()!="headless":
        var stream:=w.regional_stream
        var tested:=0;var changed:=0;var wrong:=0
        for key in stream.montanaia_visual_spacing:
            var k:Vector2i=key;var step:int=stream.montanaia_visual_spacing[k]
            if step not in [2,4] or stream._source_cut_tile(k):continue
            var mesh:=stream.base_meshes[k] as ArrayMesh
            if mesh==null or mesh.get_surface_count()==0:continue
            var ind:PackedInt32Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
            var cells:=int(stream.TILE/step)
            if ind.size()!=cells*cells*6:wrong+=1;continue
            for ix in [0,5,11]:
                for iz in [0,2,9]:
                    var aa:int=int(ix)*(cells+1)+int(iz);var bb:int=aa+cells+1;var ii:int=(int(ix)*cells+int(iz))*6
                    var alternate:bool=stream._use_measured_diagonal(k,step,ix,iz)
                    var expected:=PackedInt32Array([aa,bb,bb+1,aa,bb+1,aa+1] if alternate else [aa,bb,aa+1,bb,bb+1,aa+1])
                    if ind.slice(ii,ii+6)!=expected:wrong+=1
                    tested+=1
                    if alternate:changed+=1
            if tested>=72:break
        print("MONTANAIA ACTUAL GRID DIAGONALS ",JSON.stringify({"tested_cells":tested,"alternate":changed,"wrong":wrong}))
        check(tested>=72 and wrong==0 and (changed>0)==requested_diagonal,"actual native coarse mesh index order matches measured diagonal bitset and unchanged vertex count")
    var t:=mat.get_shader_parameter("native_ortho_chroma") as Texture2D
    check(not requested_ortho or (t!=null and t.get_width()==2400 and t.get_height()==2400),"actual runtime native 2400x2400 source chroma texture bound")
    if requested_ortho and t!=null and DisplayServer.get_name()!="headless":
        var ti:=t.get_image()
        check(ti!=null and ti.has_mipmaps() and ti.get_mipmap_count()>0,"actual native runtime texture contains mip chain")
    check(g.state=="READY" and absf(g.tire.position.x+12.)<.001 and absf(g.tire.position.z)<.001 and g.stage_score==0 and g.career_hits.hits.is_empty(),"ordinary actual READY launch unchanged coordinate and zero score")
    if patch!=null:
        check(is_instance_valid(patch.near_shape) and is_instance_valid(patch.collar_shape) and patch.near_shape.shape is ConcavePolygonShape3D,"actual source physics and collar attached to same terrain StaticBody3D")
        if DisplayServer.get_name()=="headless":
            if expanded:await expanded_physical_witness()
            else:await prior_physical_witness()
    print("MONTANAIA TARGET DECK ",JSON.stringify(target_snapshot()))
    g._select_tire(3)
    g.aim_slider.value=162.5;g.power_slider.value=13.5;g.slow_enabled=false
    check(g.career.selected_id=="motorcycle" and absf(g.aim_slider.value-162.5)<.01 and absf(g.power_slider.value-13.5)<.01,"ordinary unlocked motorcycle and same prior legal aim/power inputs")
    if not capture_out.is_empty():
        DirAccess.make_dir_recursive_absolute(capture_out);await inspect()
    var start:Vector3=g.tire.global_position
    g.tire.body_shape_entered.connect(source_contact)
    g.launch()
    check(g.state=="RUNNING","normal gameplay launch accepted without injected motion")
    var ticks:=0;var moving_capture:=false;var contact_capture:=false
    while g.state=="RUNNING" and ticks<36000:
        await physics_frame;ticks+=1
        if capture_out.is_empty() and ticks%120==0:
            trajectory_samples.append({"tick":ticks,"p":str(g.tire.global_position),"v":str(g.tire.linear_velocity),"w":str(g.tire.angular_velocity),"score":g.stage_score,"path":g.total_path,"hits":g.career_hits.hits.size()})
        if not capture_out.is_empty() and not moving_capture and g.total_path>23.:
            moving_capture=true;await snapshot_frame("05-real-gameplay-motion")
        if not capture_out.is_empty() and not contact_capture and not contact_witness.is_empty():
            contact_capture=true
            print("MONTANAIA NATIVE SOURCE CONTACT ",JSON.stringify(contact_witness))
            await snapshot_frame("06-real-source-contact-following-frame")
        # Actual gameplay motion and actual source-contact-following frame captured separately.
        # The full natural legal run is still verified headless, without force or replay.
        if not capture_out.is_empty() and moving_capture and contact_capture:break
    if capture_out.is_empty():
        print("MONTANAIA NATIVE ORTHO MOTION TRACE ",JSON.stringify(trajectory_samples))
        check(g.state!="RUNNING" and g.total_path>25.,"actual legal run naturally terminates after meaningful downhill travel")
        if patch!=null:check(source_entries>0,"actual tire solver body-shape event proves it touched genuine source collision")
        print("MONTANAIA REGISTERED ACTUAL LEGAL RUN ",JSON.stringify({"ticks":ticks,"state":g.state,"start":str(start),"end":str(g.tire.global_position),"path_m":g.total_path,"vertical_drop_m":start.y-g.tire.global_position.y,"score":g.stage_score,"distinct_hits":g.career_hits.hits.size(),"source_collision_entries":source_entries,"collar_collision_entries":collar_entries,"all_actual_ground_entries":all_ground_entries,"top_speed":g.top_speed,"failed":g.run_failed,"stars":g.run_stars,"source_patch":patch.snapshot() if patch!=null else {}}))
    else:
        check(moving_capture,"actual candidate/baseline genuine moving frame captured")
        check(contact_capture,"actual first running source solver contact followed by a native gameplay frame")
    print("MONTANAIA ORTHO NATIVE QA ",checks-bad,"/",checks)
    quit(bad)
