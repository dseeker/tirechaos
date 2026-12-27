extends SceneTree
# Search normal legal player launch settings against unchanged authored deck.
# No target repositioning, injected motion, force, or score mutation.
var g:Node3D
var out_dir:=""
var slots:Array[Dictionary]=[]
var body_ids:Dictionary={}
var actual_body_contacts:Array=[]
var nearest:Dictionary={}
var tire_radius:=0.30
func register_target_body_contact(body:Node)->void:
    if body_ids.has(body.get_instance_id()):
        var id:String=body_ids[body.get_instance_id()]
        actual_body_contacts.append({"target_id":id,"position":str(g.tire.global_position),"speed_mps":g.tire.linear_velocity.length(),"path_m":g.total_path})
func authored_slots()->void:
    for n in g.world.targets.get_children():
        if not n is DescentTarget:continue
        var t:=n as DescentTarget
        var b:CollisionObject3D=t
        if is_instance_valid(t.light_body):b=t.light_body
        elif is_instance_valid(t.moving_body):b=t.moving_body
        var shapes:Array[CollisionShape3D]=[]
        for n2 in b.find_children("*","CollisionShape3D",true,false):
            var shape:=n2 as CollisionShape3D
            if is_instance_valid(shape) and shape.shape!=null and not shape.disabled:shapes.append(shape)
        var carton_info:Dictionary={}
        if is_instance_valid(t.light_body):
            var c:CareerLightCarton=t.light_body
            var fragment_mass:=0.
            for panel in CareerLightCarton.panels(c.carton_size,c.mass):fragment_mass+=panel.mass
            var hull:Vector3=Vector3.ZERO
            for sh in shapes:
                if sh.shape is BoxShape3D:hull=(sh.shape as BoxShape3D).size
            carton_info={"model_size":str(t.career_light_size),"body_size":str(c.carton_size),"hull_size":str(hull),"mass":c.mass,"fragment_mass":fragment_mass,"aligned":hull==c.carton_size and c.carton_size==t.career_light_size and absf(fragment_mass-c.mass)<.00001,"expanded":c.carton_size!=CareerLightCarton.SIZE}
        slots.append({"target_id":t.target_id,"body":b,"shapes":shapes,"authored_seat":str(t.graze_origin),"kind":t.kind,"points":DescentTarget.POINTS[t.kind],"catalog_id":t.prop_catalog_id,"carton":carton_info})
        body_ids[b.get_instance_id()]=t.target_id
        body_ids[t.get_instance_id()]=t.target_id
func ground_ray(q:Vector3)->Dictionary:
    var p:=g.world.regional_profile as MontanaiaPilotTerrain
    var expected:float=p.collision_height(q.x,q.z)
    var query:=PhysicsRayQueryParameters3D.create(Vector3(q.x,expected+180.,q.z),Vector3(q.x,expected-150.,q.z),1)
    var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty() or hit.get("collider")!=g.world.surface:return {}
    return {"actual_y":float(hit.position.y),"expected_y":expected,"error_m":absf(float(hit.position.y)-expected)}
func shape_support(s:CollisionShape3D)->Dictionary:
    if not s.shape is BoxShape3D:return {}
    var half:Vector3=(s.shape as BoxShape3D).size*.5
    var gaps:Array[float]=[]
    for x in [-1.,1.]:
        for z in [-1.,1.]:
            var corner:Vector3=s.global_transform*Vector3(half.x*x,-half.y,half.z*z)
            var hit:=ground_ray(corner)
            if not hit.is_empty():gaps.append(corner.y-float(hit.actual_y))
    if gaps.is_empty():return {}
    return {"shape":"BoxShape3D","corners":gaps.size(),"min_bottom_gap_m":gaps.min(),"max_bottom_gap_m":gaps.max()}
func seat_report()->Array:
    var rows:Array=[]
    for slot in slots:
        var body:CollisionObject3D=slot.body
        var support:Array=[]
        for shape in slot.shapes:
            var r:=shape_support(shape)
            if not r.is_empty():support.append(r)
        rows.append({"target_id":slot.target_id,"authored_seat":slot.authored_seat,"kind":slot.kind,"points":slot.points,"catalog_id":slot.catalog_id,"carton":slot.carton,"actual_body":str(body.global_position),"collision_layer":body.collision_layer,"collision_mask":body.collision_mask,"enabled_shapes":slot.shapes.size(),"ground":ground_ray(body.global_position),"box_support":support,"mask_allows_tire":(body.collision_layer&g.tire.collision_mask)!=0 and (body.collision_mask&g.tire.collision_layer)!=0})
    return rows
func sample_closest(tick:int)->void:
    var pos:Vector3=g.tire.global_position
    for slot in slots:
        var body:CollisionObject3D=slot.body
        if not is_instance_valid(body):continue
        var delta:=body.global_position-pos
        if absf(delta.x)>16. or absf(delta.z)>16. or absf(delta.y)>25.:continue
        for shape in slot.shapes:
            if not is_instance_valid(shape) or shape.disabled:continue
            if not shape.shape is BoxShape3D:continue
            var half:Vector3=(shape.shape as BoxShape3D).size*.5
            var local:Vector3=shape.global_transform.affine_inverse()*pos
            var closest_world:Vector3=shape.global_transform*local.clamp(-half,half)
            var dist:=pos.distance_to(closest_world)
            var id:String=slot.target_id
            if not nearest.has(id) or dist<float(nearest[id].center_to_box_m):
                nearest[id]={"target_id":id,"center_to_box_m":dist,"tire_radius_m":tire_radius,"tick":tick,"path_m":g.total_path,"tire":str(pos),"box_center":str(shape.global_position),"closest_box_point":str(closest_world),"speed_mps":g.tire.linear_velocity.length(),"kind":slot.kind}
func top_nearest()->Array:
    var rows:Array=nearest.values()
    rows.sort_custom(func(a,b):return float(a.center_to_box_m)<float(b.center_to_box_m))
    return rows.slice(0,mini(5,rows.size()))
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
    var full_run:bool=OS.get_environment("MONTANAIA_FULL_RUN")=="1"
    g.aim_slider.value=aim;g.power_slider.value=power;g.slow_enabled=not full_run
    if g.state!="READY" or g.career.selected_id!="motorcycle" or absf(g.tire.position.x+12.)>.001 or absf(g.tire.position.z)>.001 or g.stage_score!=0 or not g.career_hits.hits.is_empty():quit(4);return
    if not out_dir.is_empty():
        DirAccess.make_dir_recursive_absolute(out_dir)
        await shot("01-actual-legal-ready")
    g.launch()
    if g.state!="RUNNING":quit(5);return
    tire_radius=float(g.effective_spec().get("radius",.30))
    authored_slots()
    var expanded_count:=0;var bad_cartons:=0;var shelf_count:=0;var model_ids:Array[String]=[]
    for slot in slots:
        if int(str(slot.target_id).trim_prefix("B2-SITE-"))>=70:
            shelf_count+=1
            var model_id:=str(slot.catalog_id)
            if model_id not in model_ids:model_ids.append(model_id)
        if slot.carton.is_empty():continue
        if slot.carton.expanded:expanded_count+=1
        if not slot.carton.aligned:bad_cartons+=1
    var enabled:bool="--dolomite-montanaia-accessible-targets" in OS.get_cmdline_user_args()
    print("MONTANAIA ACTUAL TARGET PHYSICAL PROFILE ",JSON.stringify({"targets":slots.size(),"expanded_cartons":expanded_count,"wrong_model_hull_fragment_mass":bad_cartons,"explicit_opt_in":enabled}))
    if bad_cartons>0 or (expanded_count>0)!=enabled:quit(6);return
    var shelf_enabled:bool="--dolomite-montanaia-natural-shelf-targets" in OS.get_cmdline_user_args()
    print("MONTANAIA ACTUAL SHELF PHYSICAL PROFILE ",JSON.stringify({"targets":slots.size(),"new_shelves":shelf_count,"models":model_ids,"native_flag":shelf_enabled}))
    if (shelf_count>0)!=shelf_enabled or (shelf_enabled and (shelf_count<10 or model_ids.size()<5)):quit(9);return
    g.tire.body_entered.connect(register_target_body_contact)
    await physics_frame
    if absf(aim-356.)<.1:print("MONTANAIA TARGET SEATS ",JSON.stringify(seat_report()))
    print("MONTANAIA LEGAL LAUNCH SETTINGS ",JSON.stringify({"requested_aim":aim,"requested_power":power,"actual_aim":g.aim_slider.value,"actual_power":g.power_slider.value,"legal_min":g.power_slider.min_value,"legal_max":g.power_slider.max_value,"tire_layer":g.tire.collision_layer,"tire_mask":g.tire.collision_mask,"tire_radius_m":tire_radius,"targets":slots.size()}))
    var ids:Array=[];var tick:=0;var contact_position:=""
    var capture_id:=OS.get_environment("MONTANAIA_NATIVE_CAPTURE_TARGET")
    var actual_capture:=false
    var captured_approach:=false
    while g.state=="RUNNING" and tick<(36000 if full_run else 720):
        await physics_frame;tick+=1
        if tick<=720:sample_closest(tick)
        for id in g.career_hits.hits:
            if str(id).begins_with("B2-SITE-") and str(id) not in ids:ids.append(str(id))
        if full_run and not out_dir.is_empty() and not captured_approach and g.total_path>float(OS.get_environment("MONTANAIA_NATIVE_APPROACH_PATH")):
            captured_approach=true
            await shot("01b-actual-natural-lower-route")
        if full_run and not out_dir.is_empty() and not actual_capture and g.career_hits.hits.has(capture_id):
            var actual_direct:=false
            for contact in actual_body_contacts:
                if contact.target_id==capture_id:actual_direct=true
            if actual_direct:
                actual_capture=true
                contact_position=str(g.tire.global_position)
                print("MONTANAIA NATIVE NATURAL CONTACT ",JSON.stringify({"target":capture_id,"actual_solver_contact":true,"path_m":g.total_path,"score":g.stage_score,"tire_position":contact_position,"injected_motion":false}))
                await shot("02-actual-authored-target-contact-following")
                for i in 12:await physics_frame
                await shot("03-actual-post-impact-gameplay")
        if not ids.is_empty() and not full_run:
            contact_position=str(g.tire.global_position)
            if not out_dir.is_empty():await shot("02-actual-authored-target-contact-following")
            break
    print("MONTANAIA LEGAL TARGET PROBE ",JSON.stringify({"aim":aim,"power":power,"ticks":tick,"path_m":g.total_path,"score":g.stage_score,"target_ids":ids,"tire_position":contact_position,"speed_mps":g.tire.linear_velocity.length(),"state":g.state,"injected_motion":false,"actual_power":g.power_slider.value,"closest_actual_box_surfaces":top_nearest(),"actual_solver_target_contacts":actual_body_contacts,"actual_hit_ledger":g.career_hits.hits,"full_natural_run":full_run,"top_speed_mps":g.top_speed,"new_diverse_target_ids":ids.filter(func(id):return int(str(id).trim_prefix("B2-SITE-"))>=70)}))
    if not out_dir.is_empty() and not ids.is_empty() and not full_run:
        for i in 12:await physics_frame
        await shot("03-actual-post-impact-gameplay")
    if full_run and not actual_capture:
        print("MONTANAIA NATIVE NATURAL NO MATCHING TARGET ",capture_id)
        if not out_dir.is_empty():await shot("04-actual-result-no-matching-target")
        quit(13);return
    quit(0)
