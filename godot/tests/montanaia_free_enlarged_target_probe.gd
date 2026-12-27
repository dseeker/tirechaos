extends SceneTree
const CareerRuntimeProfile=preload("res://scripts/career_runtime.gd")
# Public free exploration map placement and ordinary launch only.
# No direct body position/velocity injection; no career progression records.
var g:Node3D
var out_dir:=""
var enlarged_ids:Dictionary={}
var actual_contacts:Array=[]
func _initialize()->void:call_deferred("run")
func shot(label:String)->void:
    if out_dir.is_empty():return
    RenderingServer.render_loop_enabled=true
    await process_frame
    await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    if im==null or im.get_width()!=1280 or im.get_height()!=720:
        push_error("ACTUAL NATIVE FRAME unavailable");return
    im.save_png(out_dir+"/"+label+".png")
    print("MONTANAIA FREE TARGET FRAME ",JSON.stringify({"label":label,"camera":str(root.get_camera_3d().global_transform),"path_m":g.total_path,"score":g.stage_score,"tire":str(g.tire.global_position),"hit_ids":g.career_hits.hits.keys()}))
    RenderingServer.render_loop_enabled=false
func contact(body:Node)->void:
    if enlarged_ids.has(body.get_instance_id()):
        actual_contacts.append({"target_id":enlarged_ids[body.get_instance_id()],"path_m":g.total_path,"position":str(g.tire.global_position),"speed_mps":g.tire.linear_velocity.length()})
func run()->void:
    out_dir=OS.get_environment("MONTANAIA_TARGET_NATIVE_OUT")
    RenderingServer.render_loop_enabled=false
    g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g)
    for i in 4:await physics_frame
    if not g.exploration_mode or not g.career.exploring():quit(2);return
    g.explore_switch_stage(2)
    for i in 4:await physics_frame
    if not g.explore_ready() or g.biome!=2:quit(3);return
    var world:MountainWorld=g.world
    var p:=world.regional_profile as MontanaiaPilotTerrain
    if p==null or p.original_mesh==null:quit(4);return
    var spec:Dictionary=CareerRuntimeProfile.Art.lookup("motorcycle")
    var candidates:Array[Dictionary]=[]
    var enlarged:Dictionary={}
    for node in world.targets.get_children():
        if not node is DescentTarget:continue
        var target:=node as DescentTarget
        if not is_instance_valid(target.light_body) or target.light_body.carton_size==CareerLightCarton.SIZE:continue
        var body:CareerLightCarton=target.light_body
        enlarged[target.target_id]=true;enlarged_ids[body.get_instance_id()]=target.target_id
        var q:=Vector2(body.global_position.x,body.global_position.z)
        var ground_y:float=p.collision_height(q.x,q.y)
        # Actual surveyed support close to the physical enlarged target.
        # Rank multiple gentle downhill map placement options, independently
        # of any replay trajectory. Public validation may reject them.
        for r in [3.,4.5,6.]:
            for bearing in 16:
                var theta:=TAU*float(bearing)/16.
                var start:=q+Vector2(cos(theta),sin(theta))*float(r)
                if not FreeExplorePlacement.unsafe(world,start,spec).is_empty():continue
                var start_y:float=p.collision_height(start.x,start.y)
                var drop:float=start_y-ground_y
                if drop<.1 or drop>float(r)*.70:continue
                var max_step:=0.;var prev:=start_y;var bad:=false
                for j in range(1,9):
                    var xz:=start.lerp(q,float(j)/8.)
                    var h:float=p.collision_height(xz.x,xz.y)
                    if not is_finite(h):bad=true;break
                    max_step=maxf(max_step,absf(h-prev))
                    if h-prev>.35:bad=true;break
                    prev=h
                if bad or max_step>.9:continue
                var direction:Vector2=(q-start).normalized()
                var heading:=fposmod(rad_to_deg(atan2(direction.y,direction.x))+90.,360.)
                var score:=float(r)*.14+max_step*.8+absf(drop/float(r)-.23)*.8+q.distance_to(Vector2(-12,0))*.0006
                candidates.append({"target_id":target.target_id,"point":start,"aim":heading,"score":score,"box_size":str(body.carton_size),"body_mass":body.mass,"drop_m":drop})
    candidates.sort_custom(func(a,b):return float(a.score)<float(b.score))
    # Pick distinct targets when possible so failed validation does not bias all tries to one object.
    var distinct:Array[Dictionary]=[];var used:Dictionary={}
    for row in candidates:
        if used.has(row.target_id):continue
        used[row.target_id]=true;distinct.append(row)
    if distinct.size()<3:distinct=candidates
    var rank:=int(OS.get_environment("MONTANAIA_FREE_RANK"))
    if rank>=distinct.size():
        print("MONTANAIA FREE TARGET PROBE ",JSON.stringify({"rank":rank,"available":distinct.size(),"legal_placement":false,"actual_target_ids":[],"reason":"no supported public candidate"}));quit(0);return
    var selected:=distinct[rank]
    g.aim_slider.value=selected.aim
    var checked:Dictionary=await g.explore_place(selected.point,"motorcycle")
    if not checked.get("ok",false):
        print("MONTANAIA FREE TARGET PROBE ",JSON.stringify({"rank":rank,"available":distinct.size(),"legal_placement":false,"actual_target_ids":[],"reason":checked.get("reason","public placement rejected"),"chosen":selected}));quit(0);return
    if is_instance_valid(g.exploration_panel):g.exploration_panel.close()
    g.power_slider.value=5.0
    g.slow_enabled=true
    print("MONTANAIA FREE LEGAL PLACEMENT ",JSON.stringify({"rank":rank,"chosen":selected,"accepted":checked,"free_exploration":true,"career_recorded":false,"tire":str(g.tire.global_position),"actual_power":g.power_slider.value}))
    if not out_dir.is_empty():
        DirAccess.make_dir_recursive_absolute(out_dir)
        await shot("01-public-free-mode-placement")
    g.tire.body_entered.connect(contact)
    g.launch()
    if g.state!="RUNNING":quit(5);return
    var ids:Array=[];var tick:=0
    while g.state=="RUNNING" and tick<720:
        await physics_frame;tick+=1
        for id in g.career_hits.hits:
            if enlarged.has(id) and id not in ids:ids.append(id)
        if not ids.is_empty():
            if not out_dir.is_empty():await shot("02-free-mode-real-enlarged-impact")
            break
    print("MONTANAIA FREE TARGET PROBE ",JSON.stringify({"rank":rank,"available":distinct.size(),"legal_placement":true,"chosen":selected,"actual_target_ids":ids,"actual_contacts":actual_contacts,"hit_ledger":g.career_hits.hits,"path_m":g.total_path,"score":g.stage_score,"career_recorded":false,"direct_body_injection":false}))
    if not out_dir.is_empty() and not ids.is_empty():
        for i in 12:await physics_frame
        await shot("03-free-mode-real-enlarged-fragments")
    quit(0)
