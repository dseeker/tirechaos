extends SceneTree
# Original legal career stage, deliberately detached inspection camera while paused.
# Same actual environment/time/camera in each A/B. No claim these are gameplay poses.
var bad:=0
var checks:=0
var g: Node3D
var out: String
var w: MountainWorld
var helper: Node3D
func _initialize()->void:
    call_deferred("run")
func check(ok:bool,msg:String)->void:
    checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func fingerprint()->Dictionary:
    var targets: Array = []
    for t in w.targets.get_children():
        targets.append([str(t.name),str(t.position),str(t.target_id)])
    var rigid: Array = []
    for b in w.get_children():
        if b is StaticBody3D and b.has_meta("highland_survey_radius"):
            var c: Array = []
            for ch in b.find_children("*","CollisionShape3D",true,false):
                var shape: Shape3D=ch.shape
                c.append([str(ch.transform),str(shape.get_class()),str(shape.get_debug_mesh().get_aabb())])
            rigid.append([str(b.name),str(b.transform),b.collision_layer,b.collision_mask,c])
    return {"targets":targets,"fixed":rigid,"physical_bounds":w.physical_bounds(),"launch":str(g.tire.global_transform),"score":g.stage_score,"source":w.regional_profile.get("field").manifest.original_float32_le_sha256}
func snap(label:String,cam:Camera3D)->Dictionary:
    RenderingServer.render_loop_enabled=true
    for i in 4:
        await process_frame
        await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    var ok:=im!=null and not im.is_empty() and im.save_png(out+"/"+label+".png")==OK
    check(ok,"actual rendered source view "+label)
    var d:={"label":label,"camera":str(cam.global_transform),"fov":cam.fov,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
    print("SOURCE ROCK FRAME ",JSON.stringify(d))
    RenderingServer.render_loop_enabled=false
    return d
func run()->void:
    out=OS.get_environment("HIGHLAND_ROCK_OUT")
    if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
    RenderingServer.render_loop_enabled=false
    g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
    for i in 4:await physics_frame
    g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
    if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(2);return
    for i in 4:await physics_frame
    w=g.world
    check(w.regional_profile is HighlandSurveyTerrain and g.state=="READY","actual legal career measured Highland READY, no tire teleport")
    helper=w.get_node_or_null("HighlandOriginalRockArt")
    var requested:bool="--highland-original-rock-art" in OS.get_cmdline_user_args()
    check(is_instance_valid(helper)==requested,"native source art gate default absent / explicit opt-in present")
    if not requested:
        print("SOURCE ROCK DEFAULT ",JSON.stringify(fingerprint()))
        quit(bad);return
    if not is_instance_valid(helper):quit(3);return
    var report:Dictionary=helper.snapshot()
    check(report.rows.size()==3 and report.submitted_triangles==41722 and report.collision_nodes==0 and helper.find_children("*","CollisionShape3D",true,false).is_empty(),"actual three original meshes native scale, 41722 submitted triangle budget and no collision")
    for row in report.rows:
        check(row.all_vertices_exterior and row.actual_source_apron_p90_m<=.35,"actual original vertex source seating "+str(row.variant))
    g.set_process(false);g.set_physics_process(false)
    g.camera.set_process(false);g.camera.set_physics_process(false)
    var before:=fingerprint()
    if DisplayServer.get_name()=="headless":
        helper.visible=false;check(before==fingerprint(),"same actual physical collider and target identity deck")
        helper.visible=true;check(before==fingerprint(),"same original physics target identities and source bounds after art")
        print("SOURCE ROCK PHYSICAL ",JSON.stringify(before))
    else:
        for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
        paused=true
        var cam:=Camera3D.new();cam.process_mode=Node.PROCESS_MODE_ALWAYS;root.add_child(cam)
        var lens:=w.exposure.duplicate() as CameraAttributesPhysical
        lens.frustum_focal_length=42.
        lens.frustum_near=.12
        lens.frustum_far=18000.
        cam.attributes=lens
        cam.current=true
        var plan:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/highland_original_rock_seats.json"))
        var frames: Array = []
        for i in plan.rows.size():
            var r:Dictionary=plan.rows[i]
            var p:=Vector3(r.p[0],r.p[1],r.p[2])
            var n:=Vector3(r.normal[0],r.normal[1],r.normal[2])
            var horizontal:=Vector3(n.x,0.,n.z).normalized()
            var focus:=p+Vector3.UP*(.20 if i==0 else .60)
            var eye:=focus+horizontal*(8. if i==0 else 4.9)+Vector3.UP*(4.5 if i==0 else 3.2)
            var clearance:=INF
            for j in range(0,91):
                var q:=eye.lerp(focus,float(j)/100.)
                clearance=minf(clearance,q.y-helper.apron_height(q.x,q.z))
            check(clearance>.05,"actual measured detached inspection clear line of sight "+str(i))
            cam.global_position=eye;cam.look_at(focus);lens.frustum_focus_distance=eye.distance_to(focus)
            helper.visible=false
            var a:Dictionary=await snap("%02d-before"%i,cam)
            helper.visible=true
            var b:Dictionary=await snap("%02d-after"%i,cam)
            check(a.camera==b.camera and a.renderer==b.renderer,"identical actual camera/exposure/renderer pose pair "+str(i))
            frames.append([a,b])
        check(before==fingerprint(),"actual unchanged legal tire/score, source, target and rigid shapes through every A/B")
        var f:=FileAccess.open(out+"/REVIEW.json",FileAccess.WRITE)
        f.store_string(JSON.stringify({"geometry":report,"frames":frames,"same_physics":before==fingerprint(),"inspection_not_gameplay":true,"checks":checks,"bad":bad},"\t"))
        f.close()
        paused=false
    print("SOURCE ROCK PILOT QA ",checks-bad,"/",checks)
    quit(bad)
