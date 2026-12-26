extends SceneTree

var base: Node3D
var cam: Camera3D
var audit: Array = []
var out_path: String
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func collect(n: Node, result: Array[MeshInstance3D]) -> void:
    if n is MeshInstance3D:
        result.append(n)
    for c in n.get_children():
        collect(c, result)

func _run() -> void:
    out_path = OS.get_environment("ROCK_REVIEW_OUT")
    DirAccess.make_dir_recursive_absolute(out_path)
    root.size = Vector2i(1280,720)
    base = Node3D.new()
    root.add_child(base)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.background_mode = Environment.BG_COLOR
    env.environment.background_color = Color(0.18,0.22,0.26)
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color(0.72,0.79,0.89)
    env.environment.ambient_light_energy = 0.65
    env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    base.add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48,-35,0)
    sun.light_energy = 1.65
    sun.shadow_enabled = true
    base.add_child(sun)
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(120,120)
    ground.mesh = plane
    var gmat := StandardMaterial3D.new()
    gmat.albedo_color = Color(0.19,0.18,0.16)
    gmat.roughness = 1.0
    ground.material_override = gmat
    base.add_child(ground)
    cam = Camera3D.new()
    cam.fov = 43
    cam.near = 0.005
    cam.far = 250
    base.add_child(cam)
    cam.current = true
    for id in ["rock_moss_set_01","stone_01","rock_face_01"]:
        var path: String = "res://models/%s/%s_2k.gltf" % [id,id]
        var scene := load(path) as PackedScene
        if scene == null:
            failures += 1
            continue
        var model := scene.instantiate() as Node3D
        base.add_child(model)
        var meshes: Array[MeshInstance3D] = []
        collect(model, meshes)
        if meshes.is_empty():
            failures += 1
        var variant := 0
        for meshnode in meshes:
            if meshnode.mesh == null:
                failures += 1
                continue
            var transform_before := meshnode.global_transform
            var bb := transform_before * meshnode.mesh.get_aabb()
            if bb.size.length() <= 0.001:
                failures += 1
                continue
            var triangles := 0
            var pbr: Array = []
            for s in meshnode.mesh.get_surface_count():
                var arr := meshnode.mesh.surface_get_arrays(s)
                triangles += arr[Mesh.ARRAY_INDEX].size()/3 if arr[Mesh.ARRAY_INDEX] != null else arr[Mesh.ARRAY_VERTEX].size()/3
                var mat := meshnode.get_active_material(s) as BaseMaterial3D
                if mat == null:
                    failures += 1
                    continue
                var color := mat.albedo_texture
                var normal := mat.normal_texture
                var rough := mat.roughness_texture
                if color == null or normal == null or rough == null:
                    failures += 1
                pbr.append({"albedo":str(color.resource_path) if color else "", "normal":str(normal.resource_path) if normal else "", "roughness":str(rough.resource_path) if rough else "", "color_size":[color.get_width(),color.get_height()] if color else [],"normal_enabled":mat.normal_enabled,"roughness_channel":mat.roughness_texture_channel,"ao_enabled":mat.ao_enabled})
            var sample := MeshInstance3D.new()
            sample.mesh = meshnode.mesh
            for s in sample.mesh.get_surface_count():
                sample.set_surface_override_material(s,meshnode.get_active_material(s))
            base.add_child(sample)
            sample.global_transform = transform_before
            sample.position -= Vector3(bb.get_center().x,bb.position.y,bb.get_center().z)
            model.visible = false
            var size := bb.size
            var radius := maxf(size.x,maxf(size.y,size.z))
            var target := Vector3(0,size.y*0.43,0)
            for view in range(2):
                var direction := Vector3(0.80,0.48,1.0).normalized() if view == 0 else Vector3(-0.88,0.74,-0.65).normalized()
                cam.position = target+direction*radius*2.35
                cam.look_at(target,Vector3.UP)
                await process_frame
                await RenderingServer.frame_post_draw
                await process_frame
                await RenderingServer.frame_post_draw
                var image := root.get_texture().get_image()
                if image == null or image.get_width() != 1280 or image.get_height() != 720 or image.save_png(out_path+"/%s-%02d-%d.png" % [id,variant,view]) != OK:
                    failures += 1
            audit.append({"asset":id,"original_node":str(meshnode.name),"variant":variant,"native_world_aabb_size_m":[size.x,size.y,size.z],"original_world_transform":str(transform_before),"original_triangles":triangles,"surfaces":pbr,"native_scale_preserved":true})
            sample.queue_free()
            await process_frame
            variant += 1
        model.queue_free()
        await process_frame
    var file := FileAccess.open(out_path+"/GODOT-MESH-AUDIT.json",FileAccess.WRITE)
    file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"original_meshes":audit,"failures":failures}, "\t"))
    file.close()
    print("SOURCE ROCK QA ",JSON.stringify({"mesh_count":audit.size(),"failures":failures,"adapter":RenderingServer.get_video_adapter_name()}))
    quit(1 if failures else 0)
