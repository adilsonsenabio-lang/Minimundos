extends SceneTree

const SCENE = preload("res://ring_collision_sandbox.tscn")
const SEGMENT_COUNT := 12
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func _record(condition: bool, label: String) -> void:
    if not condition:
        failures.append(label)
        push_error("FAIL: " + label)
    else:
        print("PASS: " + label)

func _hits(space: PhysicsDirectSpaceState3D, point: Vector3, radius: float) -> int:
    var sphere := SphereShape3D.new()
    sphere.radius = radius
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = sphere
    query.transform = Transform3D(Basis.IDENTITY, point)
    query.collision_mask = 1
    query.collide_with_bodies = true
    query.collide_with_areas = false
    return space.intersect_shape(query, 32).size()

func _mesh_bounds(node: Node3D) -> AABB:
    var result := AABB()
    var has_bounds := false
    for item in node.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := item as MeshInstance3D
        var world_bounds := mesh_instance.global_transform * mesh_instance.get_aabb()
        result = world_bounds if not has_bounds else result.merge(world_bounds)
        has_bounds = true
    return result

func _proxy_bounds(shapes: Array[Node]) -> AABB:
    var result := AABB()
    var has_bounds := false
    for item in shapes:
        var collision := item as CollisionShape3D
        var debug_mesh := collision.shape.get_debug_mesh()
        var world_bounds := collision.global_transform * debug_mesh.get_aabb()
        result = world_bounds if not has_bounds else result.merge(world_bounds)
        has_bounds = true
    return result

func _run() -> void:
    var sandbox := SCENE.instantiate()
    root.add_child(sandbox)
    await physics_frame
    var body := sandbox.get_node("RingProxy") as StaticBody3D
    var shapes: Array[Node] = []
    for child in body.get_children():
        if child is CollisionShape3D:
            shapes.append(child)
    _record(shapes.size() == SEGMENT_COUNT, "exactly 12 convex proxy segments")
    for item in shapes:
        _record(item.shape is ConvexPolygonShape3D, "segment uses a convex ConvexPolygonShape3D")

    var space: PhysicsDirectSpaceState3D = sandbox.get_world_3d().direct_space_state
    var opening_clear := true
    for ring in [0.0, 0.08, 0.16, 0.21]:
        for sample in range(24):
            var angle := TAU * float(sample) / 24.0
            var p := Vector3(ring * cos(angle), 0.055, ring * sin(angle))
            if _hits(space, p, 0.004) != 0:
                opening_clear = false
    _record(opening_clear, "central opening clear at radii 0.00, 0.08, 0.16 and 0.21 m")

    var outer_contacts := 0
    var base_contacts := 0
    for sample in range(24):
        var angle := TAU * float(sample) / 24.0
        # glTF's Blender-to-Godot up-axis conversion mirrors the source Y axis
        # into negative Z, so the three-lobe phase is inverted in Godot space.
        var centreline := 0.30 - 0.015 * sin(3.0 * angle)
        var outer_point := Vector3((centreline + 0.058) * cos(angle), 0.055, (centreline + 0.058) * sin(angle))
        if _hits(space, outer_point, 0.008) > 0:
            outer_contacts += 1
        var base_point := Vector3(centreline * cos(angle), 0.004, centreline * sin(angle))
        if _hits(space, base_point, 0.006) > 0:
            base_contacts += 1
    _record(outer_contacts == 24, "edge contact samples around all 24 azimuths (%d/24)" % outer_contacts)
    _record(base_contacts == 24, "base contact samples around all 24 azimuths (%d/24)" % base_contacts)

    var mesh_bounds := _mesh_bounds(sandbox.get_node("RingVisual"))
    var proxy_bounds := _proxy_bounds(shapes)
    var mesh_end := mesh_bounds.position + mesh_bounds.size
    var proxy_end := proxy_bounds.position + proxy_bounds.size
    var overhang := Vector3(
        max(0.0, mesh_bounds.position.x - proxy_bounds.position.x, proxy_end.x - mesh_end.x),
        max(0.0, mesh_bounds.position.y - proxy_bounds.position.y, proxy_end.y - mesh_end.y),
        max(0.0, mesh_bounds.position.z - proxy_bounds.position.z, proxy_end.z - mesh_end.z)
    )
    var inset := Vector3(
        max(0.0, proxy_bounds.position.x - mesh_bounds.position.x, mesh_end.x - proxy_end.x),
        max(0.0, proxy_bounds.position.y - mesh_bounds.position.y, mesh_end.y - proxy_end.y),
        max(0.0, proxy_bounds.position.z - mesh_bounds.position.z, mesh_end.z - proxy_end.z)
    )
    print("MESH_AABB position=%s size=%s" % [mesh_bounds.position, mesh_bounds.size])
    print("PROXY_AABB position=%s size=%s" % [proxy_bounds.position, proxy_bounds.size])
    print("PROXY_OVERHANG_PER_AXIS=%s m" % overhang)
    print("PROXY_INSET_PER_AXIS=%s m" % inset)
    _record(overhang.x <= 0.01 and overhang.y <= 0.01 and overhang.z <= 0.01, "proxy AABB overhang <= 0.01 m on every axis")
    _record(inset.x <= 0.01 and inset.y <= 0.01 and inset.z <= 0.01, "proxy AABB inset <= 0.01 m on every axis")
    print("PROXY_SEGMENTS=%d" % shapes.size())
    print("LIMIT: static sandbox only; no dynamic rigid-body or character interaction tested")
    quit(1 if not failures.is_empty() else 0)
