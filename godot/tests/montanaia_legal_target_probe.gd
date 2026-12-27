extends SceneTree
# Search normal legal player launch settings against unchanged authored deck.
# No target repositioning, injected motion, force, or score mutation.
var g:Node3D
var out_dir:=""
func _initialize()->void:call_deferred("run")
func shot(label:String)->void:
    if out_dir.is_empty():return
    RenderingServer.render_loop_enabled=true
    await process_frame
    await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    if im==null or im.get_width()!=1280 or im.get_height()!=720:
        push_error("ACTUAL NATIVE FRAME unavailable");return
    print("MONTANAIA TARGET FRAME ",JSON.stringify({"label":label,"camera":str(root.get_camera_3d().global_transform),"path_m":g.total_path,"score":g.stage_score,"tire":str(g.tire.global_position),"hit_ids":g.career_hits.hits.keys()}))
    im.save_png(out_dir+"/"+label+".png")
    RenderingServer.render_loop_enabled=false
func run()->void:
    out_dir=OS.get_environment("MONTANAIA_TARGET_NATIVE_OUT")
    RenderingServer.render_loop_enabled=false
    g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
    for i in 4:await physics_frame
    # Eligibility fixture opens real career stage only.
    g.career.progress.clean_stars[0]=2;g.career.progress.clean_stars[1]=2
    g.career.progress.clean_scores[0]=1265;g.career.progress.clean_scores[1]=1900
    if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
    for i in 4:await physics_frame
    var p:=g.world.regional_profile as MontanaiaPilotTerrain
    if p==null or p.original_mesh==null or not p.original_mesh.has_method("inside_original"):quit(3);return
    g._select_tire(3)
    var aim:=float(OS.get_environment("MONTANAIA_TARGET_AIM"))
    var power:=float(OS.get_environment("MONTANAIA_TARGET_POWER"))
    g.aim_slider.value=aim;g.power_slider.value=power;g.slow_enabled=true
    if g.state!="READY" or g.career.selected_id!="motorcycle" or absf(g.tire.position.x+12.)>.001 or absf(g.tire.position.z)>.001 or g.stage_score!=0 or not g.career_hits.hits.is_empty():quit(4);return
    if not out_dir.is_empty():
        DirAccess.make_dir_recursive_absolute(out_dir)
        await shot("01-actual-legal-ready")
    g.launch()
    if g.state!="RUNNING":quit(5);return
    var ids:Array=[];var tick:=0;var contact_position:=""
    while g.state=="RUNNING" and tick<480:
        await physics_frame;tick+=1
        for id in g.career_hits.hits:
            if str(id).begins_with("B2-SITE-"):ids.append(str(id))
        if not ids.is_empty():
            contact_position=str(g.tire.global_position)
            if not out_dir.is_empty():await shot("02-actual-authored-target-contact-following")
            break
    print("MONTANAIA LEGAL TARGET PROBE ",JSON.stringify({"aim":aim,"power":power,"ticks":tick,"path_m":g.total_path,"score":g.stage_score,"target_ids":ids,"tire_position":contact_position,"speed_mps":g.tire.linear_velocity.length(),"state":g.state,"injected_motion":false}))
    if not out_dir.is_empty() and not ids.is_empty():
        for i in 12:await physics_frame
        await shot("03-actual-post-impact-gameplay")
    quit(0)
