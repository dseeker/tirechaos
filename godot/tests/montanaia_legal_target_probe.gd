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
        slots.append({"target_id":t.target_id,"body":b,"shapes":shapes,"authored_seat":str(t.graze_origin),"kind":t.kind})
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
        rows.append({"target_id":slot.target_id,"authored_seat":slot.authored_seat,"kind":slot.kind,"actual_body":str(body.global_position),"collision_layer":body.collision_layer,"collision_mask":body.collision_mask,"enabled_shapes":slot.shapes.size(),"ground":ground_ray(body.global_position),"box_support":support,"mask_allows_tire":(body.collision_layer&g.tire.collision_mask)!=0 and (body.collision_mask&g.tire.collision_layer)!=0})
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
    var requested_close:bool="--dolomite-montanaia-source-close-material" in OS.get_cmdline_user_args()
    var close:=p.original_mesh.source_visual.material_override as ShaderMaterial
    if (close!=null)!=requested_close:quit(7);return
    if requested_close:
        var original_tex:=close.get_shader_parameter("original_photo") as Texture2D
        var ground_tex:=close.get_shader_parameter("ground_albedo") as Texture2D
        if original_tex==null or original_tex.get_width()!=8192 or ground_tex==null:quit(8);return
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
    tire_radius=float(g.effective_spec().get("radius",.30))
    authored_slots()
    var board_resource:StandardMaterial3D
    var actual_carton:CareerLightCarton
    for target in g.world.targets.get_children():
        if target is DescentTarget and target.target_id=="B2-SITE-00":
            actual_carton=target.light_body
    if not is_instance_valid(actual_carton):quit(9);return
    board_resource=actual_carton.board
    var pbr:bool="--montanaia-cardboard-pbr-review" in OS.get_cmdline_user_args()
    var has_maps:bool=board_resource.albedo_texture!=null and board_resource.normal_texture!=null and board_resource.roughness_texture!=null and board_resource.normal_enabled and board_resource.uv1_triplanar and not board_resource.uv1_world_triplanar
    if has_maps!=pbr:quit(10);return
    if pbr and (board_resource.albedo_texture.get_width()!=512 or board_resource.normal_texture.get_width()!=512 or board_resource.roughness_texture.get_width()!=512):quit(11);return
    print("MONTANAIA SOURCE CARDBOARD MATERIAL ",JSON.stringify({"target":"B2-SITE-00","actual_board_maps":has_maps,"mass_kg":actual_carton.mass,"shape_size":str(((actual_carton.get_child(0) as CollisionShape3D).shape as BoxShape3D).size),"inertia":str(actual_carton.inertia),"albedo_path":board_resource.albedo_texture.resource_path if pbr else "","normal_path":board_resource.normal_texture.resource_path if pbr else "","roughness_path":board_resource.roughness_texture.resource_path if pbr else "","normal_scale":board_resource.normal_scale,"local_uv_scale":str(board_resource.uv1_scale)}))
    g.tire.body_entered.connect(register_target_body_contact)
    await physics_frame
    if absf(aim-356.)<.1:print("MONTANAIA TARGET SEATS ",JSON.stringify(seat_report()))
    print("MONTANAIA LEGAL LAUNCH SETTINGS ",JSON.stringify({"requested_aim":aim,"requested_power":power,"actual_aim":g.aim_slider.value,"actual_power":g.power_slider.value,"legal_min":g.power_slider.min_value,"legal_max":g.power_slider.max_value,"tire_layer":g.tire.collision_layer,"tire_mask":g.tire.collision_mask,"tire_radius_m":tire_radius,"targets":slots.size()}))
    var ids:Array=[];var tick:=0;var contact_position:=""
    while g.state=="RUNNING" and tick<720:
        await physics_frame;tick+=1
        sample_closest(tick)
        for id in g.career_hits.hits:
            if str(id).begins_with("B2-SITE-"):ids.append(str(id))
        if not ids.is_empty():
            contact_position=str(g.tire.global_position)
            var retained_board_fragments:=0
            for body in g.world.debris.get_children():
                if body is RigidBody3D and str(body.name).begins_with("Fragment_"):
                    for visual in body.get_children():
                        if visual is MeshInstance3D and visual.material_override==board_resource:retained_board_fragments+=1
            if retained_board_fragments!=6:quit(12);return
            print("MONTANAIA SOURCE CARDBOARD RELEASE ",JSON.stringify({"actual_panels_using_same_board":retained_board_fragments,"pbr":pbr,"visual_only":true}))
            if not out_dir.is_empty():await shot("02-actual-authored-target-contact-following")
            break
    print("MONTANAIA LEGAL TARGET PROBE ",JSON.stringify({"aim":aim,"power":power,"ticks":tick,"path_m":g.total_path,"score":g.stage_score,"target_ids":ids,"tire_position":contact_position,"speed_mps":g.tire.linear_velocity.length(),"state":g.state,"injected_motion":false,"actual_power":g.power_slider.value,"closest_actual_box_surfaces":top_nearest(),"actual_solver_target_contacts":actual_body_contacts,"actual_hit_ledger":g.career_hits.hits}))
    if not out_dir.is_empty() and not ids.is_empty():
        for i in 12:await physics_frame
        await shot("03-actual-post-impact-gameplay")
    quit(0)
